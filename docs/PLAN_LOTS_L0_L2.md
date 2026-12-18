# PLAN_ONLY — Lots d'implémentation proposés (à valider avant tout code)

**Date :** 2026-12-16 · **Statut :** PLAN uniquement — aucune modification n'est autorisée par ce document.
**Références :** `AUDIT_DIFFERENTIEL_RC1.md`, `implementation/gap-register.csv`, `implementation/traceability.csv`.

Règles : NATIVE_FIRST, REUSE_FIRST, DENY_BY_DEFAULT, LEAST_PRIVILEGE, EXPAND_CONTRACT, NON_REGRESSION.
Chaque lot exige DoR (source, priorité, conflit résolu, baseline, impact, réversibilité) + tests + preuves avant acceptation.

---

## L0 — Déblocage environnement PostgreSQL/Keycloak (P0)

**Objectif :** Keycloak 26.8.2 démarrable sur base dédiée, healthcheck + OIDC discovery + JWKS verts.
**Écart :** GAP-BASE-01 (`CONFIRMED_ENV_BLOCKER`).

**Décision préalable obligatoire (arbitrage humain) :**
- Option A : installer/lancer le PostgreSQL natif de l'hôte + `keycloack_db` (aligné README/PRD, isolation maximale).
- Option B : `CREATE DATABASE keycloack_db` sur l'instance partagée (`aspen-identity-postgres`) — rapide mais mélange les autorités sur un même cluster (affaiblit l'isolation annoncée ; à n'accepter qu'en dev).
- Option C : conteneur PostgreSQL dédié `keycloak-postgres` — contredit le README actuel, exigerait amendement documentaire.

**Tâches (post-décision) :**
1. Provisionner base + rôle non-superuser `keycloak_app` (cf. `scripts/init-db.sh`, idempotent).
2. `./scripts/start.sh` → `healthcheck.sh` → vérifier `.well-known/openid-configuration` + JWKS.
3. Exécuter `tests/test_isolation.sh`, `test_persistence.sh`, `test_no_secrets.sh` ; enregistrer dans `evidence-register.csv`.
4. Mettre à jour README si l'option retenue diffère du texte actuel (documentation, pas code).

**Critères d'acceptation :** `GET :9000/health/ready` = 200 ; discovery OIDC JSON valide ; realm `aspen` importé ; `docker exec` psql confirme `keycloack_db` isolée des `*_db` ASPEN.
**Rollback :** `stop.sh` + suppression de la base créée (dev uniquement).
**Tests :** `tests/test_*.sh` (4 scripts), aucun test unitaire modifié.

## L1 — Realm canonique unique (P1)

**Objectif :** une seule source de vérité pour l'export realm `aspen`.
**Écarts :** GAP-REALM-01, GAP-CICD-01 (partiel).

**Décision préalable :** confirmer `aspen-keycloack/keycloak/realm/aspen-realm.json` comme export canonique (recommandé : plus complet, `sslRequired=external`, clients techniques).

**Tâches :**
1. Documenter dans README : rôle de chaque export ; marquer `aspen-frontend/keycloak/aspen-realm.json` comme export **local-dev** ou le remplacer par un pointeur/documentation vers le canonique.
2. Aligner les champs communs divergents (clients, `sslRequired`, paramètres de session) ou justifier les différences par environnement.
3. Ajouter un check de cohérence minimal (script ou test shell comparant les `clientId` attendus) — sans créer de nouveau composant si un script existant peut l'accueillir.
4. Mettre à jour `docs/INDEX_EXIGENCES.md` si les références bougent.

**Critères d'acceptation :** un seul fichier importé par `docker-compose` ; l'autre export documenté ou retiré ; `diff` des clientId canonique connu ; tests shell verts.
**Rollback :** restaurer les deux fichiers depuis git.
**Tests :** `test_no_secrets.sh`, `test_isolation.sh` ; validation JSON du realm.

## L2 — Clients OIDC et audiences (P1)

**Objectif :** couverture d'audience complète et graphe de clients conforme aux décisions.
**Écarts :** GAP-AUD-01, GAP-CLIENT-01, GAP-CLAIM-01 (partiel), arbitrage `aspen-api`/`aspen-project-api`.

**Décisions préalables :**
- Client SPA canonique : `aspen-frontend` (realm frontend) vs `frontend-react` (realm infra) — les deux coexistent dans l'export canonique.
- Password grant (`directAccessGrantsEnabled=true`) sur client public : requis (préciser usage) ou désactivé.
- Audience PM : `aspen-project-api` (KC-PM-001) vs `aspen-api` (défaut actuel) — arbitrage déjà ouvert dans `INDEX_KC_PM`.
- Producteur du claim `account_status` : attribut utilisateur Keycloak + mapper (NATIVE_FIRST) ou décision de ne vérifier le statut que pour HIGH/CRITICAL (alors GAP-CLAIM-01 devient spec, pas bug).

**Tâches :**
1. Ajouter les `protocolMappers` d'audience manquants sur le client SPA canonique : `aspen-identity-api`, `aspen-project-api` (et `security-service` si le front appelle ce service — aujourd'hui non).
2. Trancher et appliquer le sort de `directAccessGrantsEnabled`.
3. Si `account_status` retenu : mapper attribut utilisateur `account_status` → claim (attention : attribut sensible, write restreint côté User Profile — cf. KC-06) ; sinon documenter la décision dans `DECISIONS`/écarts.
4. Mettre à jour `.env.example` des services si audiences figées.

**Critères d'acceptation :** token utilisateur réel contenant les 3 audiences ; appels Identity/Security/PM avec ce token → 200 attendus ; password grant → 401 si désactivé ; tests `JwtValidationIT`/`SecurityConfigIT` des 3 services toujours verts.
**Rollback :** export realm précédent + revert mapper.
**Tests :** tests existants des 3 services (JWT/audience) + test manuel OIDC réel.

## L3 — Realm socle durci (P1, après L1–L2)

- `KC_FEATURES` : désactiver features dépréciées (`identity-brokering-api:v1`, `twitter-broker:v1` — GAP-PUB-01).
- Client policies natives : interdire `directAccessGrants`/`implicit` aux clients publics si confirmé ; valider redirect URIs par environnement.
- Revue des rôles `security.*` `[HYPOTHÈSE À VALIDER]` (GAP-ORG-01) : confirmer ou retirer.
- `sslRequired`, `bruteForce`, `passwordPolicy`, durées de session : aligner sur KC-UP-18 (fraîcheur) et documenter les valeurs.

## L4 — Délivrabilité & parcours compte (P1, après L0–L3)

- SMTP par environnement (secret externalisé, GAP-SMTP-01) ; test envoi réel `send-verify-email`/`execute-actions-email`.
- Parcours inscription réel de bout en bout (Identity `createUser` → email → activation) —qualifie KC-07/KC-14/KC-20.

## Suite (rappel, non détaillée ici)

L5 sessions/JWT résiduel · L6 MFA+step-up · L7 Google brokering · L8 user profile/flows/thèmes · L9 événements/observabilité · L10 CI/CD + continuité + conformité.

---

## En attente avant L0

| # | Arbitrage | Impact |
|---|---|---|
| A1 | PostgreSQL : natif / partagé / conteneur dédié | débloque tout runtime |
| A2 | Realm canonique = export `aspen-keycloack` ? | L1 |
| A3 | Password grant SPA : requis ? | L2/L3 |
| A4 | Audience PM `aspen-project-api` vs `aspen-api` | L2 |
| A5 | `account_status` : claim Keycloak ou spec HIGH/CRITICAL only | L2 |
