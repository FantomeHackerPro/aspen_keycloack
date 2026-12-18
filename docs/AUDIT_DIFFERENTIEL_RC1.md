# ASPEN — Rapport d'analyse différentielle (AUDIT_ONLY)

**Date :** 2026-12-16 · **Mode :** AUDIT_ONLY (aucun code/config/schéma modifié)
**Référentiel :** ASPEN-KEYCLOAK-PRD-v1.0.0-rc1 (`docs/PRD-KEYCLOAK-GLOBAL.md`, `docs/index/module-index.json`)
**Périmètre inspecté :** `aspen-keycloack`, `identity-service`, `project-management-service`, `securirty-service` (sic), `aspen-frontend`, runtime Docker local.

> Ce rapport constitue la première baseline réelle. Les statuts PRD-* restent
> **candidats** ; aucun écart n'est déclaré définitif sans exécution de test.
> Registres tenus à jour : `implementation/baseline.csv`, `implementation/gap-register.csv`.

---

## 1. Baseline technique constatée

| Composant | Version | Commit | État |
|---|---|---|---|
| Keycloak | `26.8.2` (image locale `aspen-keycloak-keycloak:26.8.2`, quay.io) | `b5bde4a` | **NE DÉMARRE PAS** — voir GAP-BASE-01 |
| identity-service | Spring Boot 4.2.0, Java 25 | `7e5bda8` | I0–I11 + intégration Keycloak livrés ; `mvnw verify` 325/325 documenté vert |
| project-management-service | Spring Boot 4.2.0, Java 25 | `d0670ba` | JWT local + chaîne de décision Security par domaine ; modes stub/rest |
| security-service | Spring Boot 4.2.0, Java 25 | `e074269` | S0–S8 livrés (audit, permissions, rôles, assignments, décision, policies) ; 196 tests documentés |
| aspen-frontend | React 19, keycloak-js 26 | `1555a0d` | OIDC Auth Code + PKCE S256, check-sso, renewal silencieux |
| PostgreSQL | **aucune instance native** | — | port 5432 = conteneur `aspen-identity-postgres` (postgres:16-alpine) |

Keycloak 26.8.2 est une version réelle et épinglée (26.8.3 publiée le 2026-12-15 — montée de version possible via `scripts/upgrade.md`, non urgente).

## 2. Constat bloquant — environnement

**GAP-BASE-01 (P0, CONFIRMED_ENV_BLOCKER).** Le README et le PRD supposent un
PostgreSQL **natif** de l'hôte avec la base `keycloack_db`. En réalité :

- aucune instance PostgreSQL native n'est installée/lancée (services et processus vides) ;
- `host.docker.internal:5432` aboutit au conteneur `aspen-identity-postgres`, qui héberge `identity_db` et `backup_test` — **pas de `keycloack_db`** ;
- `docker logs aspen-keycloak` : `PSQLException: Connection to host.docker.internal:5432 refused` puis échec de démarrage.

**Conséquence :** toute qualification runtime Keycloak (realm, OIDC, sessions,
MFA, flows) est **NOT_EXECUTED** tant que l'environnement n'est pas rétabli.
Conteneurs remis dans leur état initial après constat (stoppés).

**Arbitrage requis :** (a) installer/lancer le PostgreSQL natif prévu, ou
(b) créer `keycloack_db` sur l'instance partagée (affaiblit l'isolation annoncée),
ou (c) redéfinir l'architecture (ex. PostgreSQL conteneurisé dédié — contraire
au README actuel). Ne pas trancher seul.

## 3. Analyse par module (26 domaines)

Légende : ✅ existant qualifié partiellement · 🟡 partiel/non qualifié · 🔴 absent ou non conforme · ⚪ non assessé (runtime down).

| Module | Statut constaté | Principales preuves / écarts |
|---|---|---|
| KC-01 Infra/déploiement | 🟡 EXISTING_PARTIAL | Compose prod/local sain (ports localhost, durcissement conteneur, health :9000). **Bloqué par GAP-BASE-01**. Pas de CI. Sauvegarde pg_dump présente. |
| KC-02 Realm/gouvernance | 🟡 EXISTING_PARTIAL | Realm `aspen` minimal mais réel (password policy, brute force, SSL external, events ON). **GAP-REALM-01** : deux exports divergents, aucune source unique. |
| KC-03 Clients OIDC | 🟡 EXISTING_PARTIAL | 6 clients catégorisés (SPA public PKCE, bearer-only audience, service accounts). **GAP-CLIENT-01** : `directAccessGrantsEnabled=true` sur clients publics ; audiences partielles (GAP-AUD-01). |
| KC-04 Client Policies/Profiles | 🔴 MISSING_CONFIG | Aucun `clientProfile`/`clientPolicy` dans l'export ; mécanisme 100 % natif disponible en 26.8. |
| KC-05 Authentication Flows | 🔴 NOT_ASSESSED | Aucun flow custom ; dépend de GAP-BASE-01 pour qualification runtime. Capacités natives : browser, registration, reset, step-up via `max_age`/ACR. |
| KC-06 User Profile/attributs | 🟡 EXISTING_PARTIAL | Attribut `permissions` + `aspenIdentityId` utilisés ; pas de User Profile déclaratif gouverné (GAP-UP-01). |
| KC-07 Inscription/activation | 🟡 EXISTING_PARTIAL | Identity pilote Admin REST (createUser, VERIFY_EMAIL+UPDATE_PASSWORD, activation progressivedocumentée). **GAP-SMTP-01** : pas de SMTP → emails non délivrés. |
| KC-08 Mots de passe/credentials | 🟡 EXISTING_PARTIAL | Password policy realm forte (12+, classes, historique 5). Politique fine (expiration, hash) à qualifier vs KC-UP-18/19/20. |
| KC-09 Sessions/SSO/révocation | 🟡 EXISTING_PARTIAL | Admin REST sessions/events utilisé par Identity ; JWT 300 s. **GAP-SESS-01** : pas de preuve de refus de JWT résiduel selon criticité ; SLO front-channel configuré. Runtime non qualifié. |
| KC-10 Jetons/scopes/mappers | 🟡 EXISTING_PARTIAL | Validation locale forte dans les 3 services (JWKS, iss, aud, exp, kid blocklist). **GAP-AUD-01** : audiences `aspen-identity-api`/`aspen-project-api` non mappées sur tokens utilisateurs. |
| KC-11 Auth interservices | 🟡 EXISTING_PARTIAL | client_credentials + audience dédiée (`aspen-security-service`→`aspen-identity-api`, scopes `security.decide`/`identity.read`). TECHNICAL_AND_USER_PROOF : claim `account_status` + `azp` côté décision ; preuve utilisateur complète à qualifier (OPEN-DEC-01/02). |
| KC-12 Step-up/réauth | ⚪ NOT_ASSESSED | Préparé côté Identity (OPEN-DEC-08 « Step-Up en préparation design ») ; rien dans realm (max_age/ACR). Dépend KC-05/KC-09/KC-10. |
| KC-13 MFA | 🔴 MISSING_CONFIG | Aucun OTP/WebAuthn/flow conditionnel ; KC-UP-20 non couvert. Natif disponible. |
| KC-14 Récupération comptes | 🟡 EXISTING_PARTIAL | execute-actions-email + send-verify-email implémentés ; **GAP-SMTP-01** bloque la délivrabilité ; récupération exceptionnelle 72 h non qualifiée. |
| KC-15 Brokering/Google | 🔴 MISSING | Aucun IdP ; placeholder `REMPLACER_PAR_CLIENT_ID_GOOGLE` dans realm frontend ; `loginWithIdp` prêt côté front. |
| KC-16 Rôles/groupes/permissions tech | 🟡 EXISTING_PARTIAL | Security Service porte permissions/rôles/assignments en base (autorité métier) ; realm ne garde que `aspen_user` + 3 rôles `security.*` **[HYPOTHÈSE À VALIDER]** (GAP-ORG-01). Alignement deny-by-default à qualifier. |
| KC-17 Admin/délégation | ⚪ NOT_ASSESSED | Console admin master ; realm-management `manage-users` au service account Identity. Séparation des devoirs/approbations non qualifiée. |
| KC-18 Événements/SPI | 🟡 EXISTING_PARTIAL | Events + admin events natives ON (rétention 30 j) ; consommation par **pull** Admin REST `/events` dans Identity ; aucun SPI (GAP-EVT-01). |
| KC-19 Thèmes/UI | 🔴 MISSING | Aucun thème custom ; keycloakify/thème non présent. |
| KC-20 SMTP/notifications | 🔴 MISSING_CONFIG | `smtpServer` absent du realm (GAP-SMTP-01). |
| KC-21 Crypto/rotation clés | ⚪ NOT_ASSESSED | JWKS standard ; rotation planifiée et compromission (`blockedKeyIds`) partiellement couverts côté Identity (`JwtHeaderValidator`) ; politique realm à qualifier. |
| KC-22 Durcissement | 🟡 EXISTING_PARTIAL | Conteneur durci, TLS profil prod, headers realm, CORS strict, algorithmes imposés. **GAP-PUB-01** : features dépréciées activées (`identity-brokering-api:v1`, `twitter-broker:v1`). |
| KC-23 Config as Code/CI/CD | 🔴 ABSENT_PARTIAL | Realm exporté en JSON (bon début) mais **deux sources divergentes** (GAP-REALM-01) ; pas de CI pour ce dépôt (GAP-CICD-01). |
| KC-24 Audit/supervision | 🟡 EXISTING_PARTIAL | Audit métier complet côté Security/Identity ; métriques Keycloak exposées (:9000) non collectées ; logs JSON en prod. |
| KC-25 Sauvegarde/continuité | 🟡 EXISTING_PARTIAL | backup/restore pg_dump Keycloak DB OK (scripts + tests) ; **dépend de GAP-BASE-01** ; continuité des 3 bases ASPEN hors dépôt. |
| KC-26 Tests/conformité | 🟡 EXISTING_PARTIAL | Tests backends riches (325+196+99) ; tests shell Keycloak présents non exécutés ; e2e frontend Playwright ; aucune qualification transversale exécutée. |

## 4. Capacités natives Keycloak 26.8.x à exploiter (NATIVE_FIRST)

Qualifiées par connaissance de la version épinglée — à re-vérifier sur doc 26.8 :

- **Déclarative User Profile** (attributs, permissions read/write, validation) → KC-06.
- **Client Policies / Client Profiles** (conditions, forbid flows, audience) → KC-04/KC-03.
- **Authentication Flows** modulaires + **step-up** (`max_age`, ACR/AMR, `AUTH_TIME`) → KC-05/KC-12.
- **WebAuthn + OTP + conditional OTP** → KC-13 (MFA native, progressive via flow).
- **Identity Brokering** (Google OIDC, first-broker-login, mappers) → KC-15.
- **Organizations** (natif depuis 25/26) — évaluer vs autorité PM avant usage → KC-16.
- **Events + Admin Events + event listeners SPI** → KC-18/KC-24.
- **Token exchange, PAR, CIBA, device auth** — candidates, non requises par le PRD à ce stade.
- **SMTP, themes (Thymeleaf/keycloakify), brute force, password policies** → KC-08/KC-19/KC-20/KC-22.

## 5. Backlog différentiel proposé (ordre dépendant de l'audit)

Incréments **sans code** tant que DoR non validée ; chaque lot = petit changement traçable.

| # | Lot | Contenu | Dépendances | Écarts couverts |
|---|---|---|---|---|
| L0 | **Lever le blocage environnement** | Arbitrage PostgreSQL (natif vs conteneur dédié vs base partagée) ; créer `keycloack_db` + rôle ; démarrer Keycloak ; `healthcheck.sh` + discovery + JWKS verts | — | GAP-BASE-01 (P0) |
| L1 | **Realm canonique unique** | Choisir l'export de référence (probablement `aspen-keycloack`), aligner l'export frontend ou le marquer dev-only ; documenter | L0 | GAP-REALM-01, GAP-CICD-01 |
| L2 | **Clients & audiences** | Client SPA canonique (PKCE seul ou arbitrage password grant) ; mappers d'audience `aspen-identity-api`, `aspen-project-api` ; qualifier `aspen-api` vs audiences dédiées | L1 | GAP-CLIENT-01, GAP-AUD-01, arbitrage PM `aspen-api`/`aspen-project-api` |
| L3 | **Realm socle durci** | Désactiver `directAccessGrants` si arbitré, features dépréciées (`KC_FEATURES`), politique realm review, rôles `security.*` validés | L1, L2 | GAP-PUB-01, GAP-ORG-01, GAP-CLIENT-01 |
| L4 | **Délivrabilité & parcours compte** | SMTP par environnement ; valider VERIFY_EMAIL/UPDATE_PASSWORD/execute-actions ; run parcours inscription réel | L0–L3 | GAP-SMTP-01, KC-07/KC-14/KC-20 |
| L5 | **Sessions & tokens** | Qualifier TTL 300 s vs criticité ; test JWT post-révocation ; décider need session-state check ; SLO réel | L2 | GAP-SESS-01, KC-09/KC-10 |
| L6 | **MFA & step-up** | OTP/WebAuthn natif, flow conditionnel, ACR pour actions critiques | L3, L5 | GAP-MFA-01, KC-12/KC-13 |
| L7 | **Brokering Google** | IdP + first-broker-login + mapping ASPEN | L4, L6 | GAP-IDP-01, KC-15 |
| L8 | **Gouvernance avancée** | Client policies/profiles, user profile déclaratif, thèmes | L3 | GAP-FLOW-01, GAP-UP-01, KC-04/KC-06/KC-19 |
| L9 | **Événements & observabilité** | Qualifier pull `/events` vs listener SPI ; collecte métriques ; audit coverage | L5 | GAP-EVT-01, GAP-OPS-01, KC-18/KC-24 |
| L10 | **Continuité & conformité** | Backup/restore drill incluant base Keycloak ; CI realm ; tests transverses OIDC e2e | L0–L9 | GAP-CICD-01, GAP-OPS-01, KC-23/KC-25/KC-26 |

## 6. Conflits et points ouverts (consignés, non arbitrés)

1. **PostgreSQL** : architecture documentée (natif) vs réalité (conteneur identity). → arbitrage humain.
2. **Deux realm exports** divergents → source de vérité à désigner.
3. **Password grant** sur clients publics SPA → requis ou à retirer.
4. **Audience PM** : `aspen-api` vs `aspen-project-api` (déjà ouvert dans `INDEX_KC_PM`).
5. **Rôles `security.*`** marqués `[HYPOTHÈSE À VALIDER]` dans le realm.
6. **`account_status` claim** : consommé par Security (`JwtClaimMapping`) mais **aucun producteur identifié** (ni mapper realm, ni écriture Identity) → GAP-CLAIM-01, probablement à couvrir par un attribut utilisateur + mapper, sous réserve d'arbitrage.
7. Dépôt `securirty-service` (orthographe) — cosmétique, à arbitrer pour renommage éventuel.

## 7. Prochaine action

1. Présenter ce rapport et obtenir l'arbitrage **GAP-BASE-01** (PostgreSQL) — bloque toute qualification runtime.
2. Puis **L1+L2** : realm canonique + clients/audiences (configuration seule, réversible).
3. Mettre à jour `progress/CURRENT_STATE.md` / `NEXT_ACTION.md` après chaque lot.

**Fait :** audit documentaire + runtime partiel, baseline et gap-register remplis.
**Reste à faire :** exécuter les tests shell (`tests/test_*.sh`) et `mvnw verify` des services une fois la base disponible ; qualifier chaque PRD-* par exécution.
**Décisions attendues :** voir §6 — en priorité l'arbitrage PostgreSQL.
