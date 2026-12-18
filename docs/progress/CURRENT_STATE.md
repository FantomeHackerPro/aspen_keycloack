# État courant (16 décembre 2026 — fin L0–L3 + L4 partiel)

**Mode :** IMPLEMENT_MODULE — L0, L1, L2(audiences), L3, L4(SMTP) terminés ; `account_status` (A5), password grant (A3), parcours compte complet et SMTP prod en attente.

## Réalisé (lot L0 — preuves : `docs/qualification/evidence-register.csv` EV-L0-001..007)

- **PostgreSQL natif (A1)** : instance portable hors repo `D:/ECE/FGP/Aspen/pgsql-runtime` (initdb, port **5433** pour ne pas entrer en conflit avec le mapping 5432 du conteneur `aspen-identity-postgres`). Base `keycloack_db` + rôle `keycloak_app` non-superuser. `KEYCLOAK_DB_PORT=5433` côté hôte ; conteneur via `host.docker.internal:5433`. `scripts/_pg.sh` supporte `PG_BIN_DIR`.
- **Realm import (KC 26)** : `keycloak/realm/aspen-realm.json` corrigé — retrait des champs obsolètes `nodeReps` (ClientRepresentation) et du bloc `users`/`serviceAccountClientRoles` (UserRepresentation). Import réussi, realm `aspen` présent avec ses clients.
- **Rôles compte de service** : `manage-users`, `view-users`, `query-users`, `view-events` (realm-management) attribués au service account `aspen-identity-admin` — non exprimables dans le JSON realm en KC 26 ; automatisé par `scripts/post-import-setup.sh` (idempotent).
- **Keycloak 26.8.2 UP et healthy** : `/health/ready` = 200 sur :8080/:9000.
- **Tests shell — 4/4 PASS** : `test_no_secrets`, `test_isolation` (aucun PG conteneur, rôle non-superuser, isolation des bases), `test_persistence` (données survivant au redémarrage), `test_backup_restore` (pg_dump/pg_restore sur base de test).

## Baselines microservices (inchangées, toujours vertes)

- identity-service `7e5bda8` : 412 tests · security-service `e074269` : 197 tests · project-management `d0670ba` : 310 tests · frontend `1555a0d` : 187 tests.

## Arbitrages enregistrés

- **A1** PostgreSQL natif → appliqué (portable 5433). Reste à documenter le démarrage de l'instance (pas de service Windows).
- **A2** realm canonique = `aspen-keycloack/keycloak/realm/aspen-realm.json` (export frontend divergent à traiter en L1).
- **A3** password grant SPA : qualification ultérieure (GAP-CLIENT-01 ouvert).
- **A4** audience PM = `aspen-project-api` (à appliquer en L2).
- **A5** `account_status` : NON arbitré — GAP-CLAIM-01 reste ouvert (P1).

## Réalisé (lot L1 — preuve EV-L1-001)

- **Realm canonique unique** (A2) : `keycloak/realm/aspen-realm.json` déclaré source de vérité dans le README. Fixture `aspen-frontend/keycloak/aspen-realm.json` rétrogradé en dev-only non autoritatif (`keycloak/README.md` + docs frontend alignés, client `aspen-api` aligné `publicClient=false`). Deltas intentionnels documentés.

## Réalisé (lot L2 — audiences, preuve EV-L2-001)

- **Audiences dédiées** : clients bearer-only `aspen-identity-api` et `aspen-project-api` créés (JSON canonique + Admin REST à chaud — pas de réimport, secrets préservés). `security-service` et `aspen-api` existaient déjà.
- **Mappers** : `audience-aspen-identity-api`, `audience-aspen-project-api`, `audience-security-service` ajoutés au client SPA `aspen-frontend` (JSON + live).
- **Preuve token réel** : utilisateur temporaire → `aud=[aspen-project-api, aspen-api, aspen-identity-api, security-service, account]` — couvre identity (`aspen-identity-api`), PM (`aspen-project-api`, A4 appliqué) et security (`USER_BEARER` propagé par Identity). Utilisateur supprimé après test.
- `audience-aspen-api` conservée pour compatibilité (à retirer après bascule des env — NON_REGRESSION).
- **Reste de L2** : claim `account_status` — A5 non arbitré, GAP-CLAIM-01 ouvert.

## Réalisé (lot L3 — durcissement realm, preuve EV-L3-001)

- **GAP-PUB-01 résolu** : `KC_FEATURES_DISABLED=identity-brokering-api,twitter-broker` dans `x-keycloak-env` (profils local+prod) — warnings deprecation absents après recreate. SPI `should-attach-route` désactivé. ⚠️ `identity-brokering-api` désactivé entièrement : à réactiver (v2) au lot Google IdP (L7).
- **`fullScopeAllowed=false`** sur `aspen-frontend` (déprécié) + scopeMappings realm limité à `aspen_user` — token vérifié : `realm_access.roles=[aspen_user, offline_access, uma_authorization]`, aud inchangé.
- **Rôles `security.*` retirés** (JSON + live, 3×204) : aucun consommateur — Security Service est l'autorité unique (son converter ignore `realm_access`). GAP-ORG-01 → IN_PROGRESS (reste délégation admin console KC-16/17).
- **Settings realm audités** (déjà conformes) : sslRequired=external, bruteForce 5 échecs, passwordPolicy length(12)+complexité+history(5), accessToken 5 min, SSO idle 30 min / max 10 h, revokeRefreshToken, refreshTokenMaxReuse=0, events+adminEvents ON.
- **Non fait L3** : `directAccessGrantsEnabled` sur SPA — A3 non arbitré (GAP-CLIENT-01 ouvert) ; client policies/redirect URIs par env à traiter avec la qualification multi-env ; client `frontend-react` dupliqué à qualifier (legacy).

## Réalisé (lot L4 — SMTP, preuve EV-L4-001)

- **Mailpit v1.34.1** ajouté au compose (profil `local` uniquement, SMTP :1025, UI/API :8025, réseau interne — Keycloak joint via `mailpit:1025`).
- **`smtpServer` du realm** configuré par `scripts/post-import-setup.sh` (`configure_smtp`, idempotent) depuis `ASPEN_SMTP_*` du `.env` — volontairement **hors realm JSON** (hôte/relais par environnement, secret externalisé). `.env.example` documenté.
- **Preuve réelle** : utilisateur temporaire → `execute-actions-email` (UPDATE_PASSWORD + VERIFY_EMAIL) → email capturé dans mailpit → lien `login-actions/action-token` → HTTP 200. Utilisateur supprimé.
- **L5 partiel — révocation JWT prouvée (EV-L5-001, GAP-SESS-01 IN_PROGRESS)** : introspection RFC7662 native. Piège KC ≥26.6.2 : le client introspecteur doit figurer dans `aud` du token → pattern retenu = client confidentiel dédié `aspen-*-introspect` + audience mapper `included.custom.audience` sur `aspen-frontend` (realm JSON + live à jour). Après `logout` session : `active=false` immédiat vs JWT local valide 300s → borne résiduelle documentée. Reste : câbler l'introspection côté identity-service/PM pour actions HIGH/CRITICAL (code service).
- **Secret `aspen-identity-admin` régénéré** (test introspection) → identity-service relancé avec nouveau secret, health 200, aucun 401.
- **Validation JWT bout-en-bout prouvée** (EV-L4-003) : token utilisateur réel (client `aspen-frontend`) accepté par identity-service sur `/api/v1/identities/me` → 404 métier (signature + `iss` + `aud=aspen-identity-api` OK).
- **Parcours createUser complet non exécutable pour l'instant** : `POST /api/v1/identities` exige `USER_CREATE` via security-service (non démarré → fail-closed 503) et aucun endpoint public de registration n'existe — la création de compte est-elle admin-driven ? À qualifier avec l'équipe Identity.
- **Reste L4** : SMTP prod = renseigner `ASPEN_SMTP_*` du vrai relais (GAP-SMTP-01 → RESOLVED_DEV).

## Réalisé (intégration identity-service — preuve EV-L4-002)

- **identity-service UP** : `mvnw spring-boot:run` profil `local`, port **8090** (8080 = Keycloak), `identity_db` via conteneur `aspen-identity-postgres` (mot de passe rôle réaligné sur l'env du conteneur), `KEYCLOAK_ADMIN_CLIENT_SECRET` = secret réel du client `aspen-identity-admin`. Health 200, Flyway OK.
- **GAP-KC262-01 résolu (P0)** : Keycloak **26.8.2 exige `aud`=URL Admin REST + `scope`=kc-admin-api** pour l'Admin API (changement cassant RFC 9700) — le client service `aspen-identity-admin` était rejeté 401 malgré ses rôles. Correctifs : `kc-admin-api` ajouté aux `defaultClientScopes` (JSON canonique + live), rôles `realm-management` portés dans le **rôle scope** du client (`fullScopeAllowed=false` conservé), mapper parasite retiré. Admin REST `users`/`events` → **200** ; polling événements identity récupéré.
- **`post-import-setup.sh` étendu** : `assign_client_scope_roles` + `ensure_kc_admin_api_scope` (idempotent, résolution exacte du scope — le filtre `?name=` est approximatif).
- **À retenir pour tout futur client admin Keycloak** : toujours assigner le client scope `kc-admin-api` ; ne jamais désactiver `spi-admin-audience-check`.

## Écarts encore ouverts

11 gaps dans `docs/implementation/gap-register.csv` (GAP-REALM-02 comptes démo P2, GAP-CLIENT-01/A3, GAP-CLAIM-01/A5, GAP-IDP-01, GAP-MFA-01, GAP-UP-01, GAP-FLOW-01, GAP-SESS-01, GAP-EVT-01, GAP-ORG-01 partiel, GAP-CICD-01, GAP-OPS-01 — GAP-SMTP-01 résolu en dev, GAP-KC262-01 résolu).

## Non fait

- Aucun token utilisateur de bout en bout testé (pas de compte de test créé dans le realm).
- Realm toujours minimaliste : SMTP, IdP Google, MFA, client policies, user profile, events listeners absents (lots L4–L10).
- `traceability.csv` : qualification toujours NOT_EXECUTED (les preuves runtime L0 ne qualifient pas encore les exigences fonctionnelles).
