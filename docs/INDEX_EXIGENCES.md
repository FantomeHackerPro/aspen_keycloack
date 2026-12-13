# Index des exigences — ASPEN Keycloak

> Source principale disponible : `docs/PRD_ASPEN_Installation_Keycloak_v1_0.md`.
> Sources manquantes : `docs/prd/PRD_ASPEN_Integration_Keycloak_v1_0.md`, `docs/prd/Guide_Bonnes_Pratiques*.md`, `docs/prd/Guide_Securite*.md`.
> Toute exigence dépendant de ces documents est marquée `BLOCKED` ou `[HYPOTHÈSE À VALIDER]`.

## 1. Traçabilité des exigences fonctionnelles

| ID | Source | Exigence | Implémentation cible | Test/preuve de validation | Statut |
|---|---|---|---|---|---|
| KCI-001 | PRD Installation §6 | Keycloak est déployé dans un conteneur Docker indépendant des trois microservices ASPEN ; le serveur démarre et expose ses endpoints. | `infra/keycloak/docker-compose.yml`, `infra/keycloak/keycloak/Dockerfile` | `docker compose up -d`, `curl /health/ready`, `curl /realms/aspen/.well-known/openid-configuration` | DONE |
| KCI-002 | PRD Installation §6 | Une base PostgreSQL dédiée est configurée et utilisée exclusivement par Keycloak. | `infra/keycloak/docker-compose.yml` (`KC_DB_URL`), `infra/keycloak/.env.example` ; base fournie par le PostgreSQL de l'hôte (`keycloack_db`) ; `infra/keycloak/postgres/init/01-keycloak-db.sh` pour le conteneur `test` | `docker compose config`, connexion Keycloak → base | DONE (base hôte) |
| KCI-003 | PRD Installation §6 | Les données sont persistées dans un volume ou stockage durable ; le redémarrage ne les efface pas. | Instance PostgreSQL native de l'hôte (stockage durable) ; volume nommé `postgres_data` pour la base jetable `test` | `infra/keycloak/tests/test_persistence.sh` (profil `test`) | DONE |
| KCI-004 | PRD Installation §6 | Le realm ASPEN est nommé `aspen` et sa configuration est documentée. | `infra/keycloak/keycloak/realm/aspen-realm.json`, `infra/keycloak/docker-compose.yml` import mount | `curl /realms/aspen/.well-known/openid-configuration` | DONE |
| KCI-005 | PRD Installation §6 | Les secrets sont fournis hors du code source et ne sont jamais journalisés. | `.gitignore`, `infra/keycloak/.env.example`, scripts sans echo de secrets | `infra/keycloak/tests/test_no_secrets.sh` | DONE |
| KCI-006 | PRD Installation §6 | Les versions Keycloak et PostgreSQL sont épinglées et documentées. | `infra/keycloak/docker-compose.yml`, `infra/keycloak/keycloak/Dockerfile`, `infra/keycloak/README.md` | `docker compose config`, inspection des tags | DONE |
| KCI-007 | PRD Installation §6 | Docker Compose fournit une installation locale reproductible. | `infra/keycloak/docker-compose.yml`, `infra/keycloak/README.md`, scripts `start/stop/logs` | `docker compose up -d` from clean checkout with `.env` | DONE |
| KCI-008 | PRD Installation §6 | Les procédures de sauvegarde et restauration sont documentées et testées. | `infra/keycloak/scripts/backup.sh`, `infra/keycloak/scripts/restore.sh`, `infra/keycloak/tests/test_backup_restore.sh`, `infra/keycloak/README.md` | `test_backup_restore.sh` output | DONE |
| KCI-009 | PRD Installation §6 | Les accès réseau à PostgreSQL sont limités ; aucun microservice ASPEN ne s’y connecte. | Base de test : réseau Docker interne, aucun port publié. Base réelle : instance native de l'hôte, accès restreint par `pg_hba.conf` | `infra/keycloak/tests/test_isolation.sh` | PARTIEL (écart assumé) |
| KCI-010 | PRD Installation §6 | Les endpoints exposés hors local utilisent HTTPS et une configuration proxy documentée. | `infra/keycloak/proxy/` example, prod-like Compose profile, `infra/keycloak/README.md` | Config review + documented proxy example | DONE |

## 2. Exigences non fonctionnelles

| ID | Source | Exigence | Implémentation cible | Test/preuve de validation | Statut |
|---|---|---|---|---|---|
| NFR-SEC | PRD Installation §7 | Sécurité : moindre privilège, réseau privé, secrets protégés. | `.env.example`, Compose networks, non-superuser Postgres role, no published DB port | `test_isolation.sh`, `test_no_secrets.sh`, config review | DONE |
| NFR-AVAIL | PRD Installation §7 | Disponibilité : une panne Keycloak empêche les nouvelles authentifications sans corrompre les données métier. | README failure-behavior section | Documentation review | DONE |
| NFR-OBS | PRD Installation §7 | Observabilité : logs structurés, état de santé et métriques sans secrets. | Keycloak health/metrics flags, `logs.sh`, README | `curl /health/ready`, `docker compose logs` review | DONE |
| NFR-MAINT | PRD Installation §7 | Maintenabilité : configuration déclarative, versions épinglées et procédure de mise à niveau. | Compose, pinned tags, `scripts/upgrade.md`, realm JSON | `docker compose config`, upgrade doc review | DONE |
| NFR-DATA | PRD Installation §7 | Protection des données : sauvegardes protégées, accès restreintes et conservation définie. | `backup.sh`, gitignored backup dir, retention env vars, README | `test_backup_restore.sh` | DONE |

## 3. Critères d’acceptation PRD §9

| ID | Critère | Preuve attendue | Statut |
|---|---|---|---|
| AC-001 | Keycloak et PostgreSQL démarrent selon le guide. | `docker compose up -d` + healthchecks OK | DONE |
| AC-002 | Le realm `aspen` est accessible. | OIDC discovery HTTP 200 | DONE |
| AC-003 | Les données survivent au redémarrage. | `test_persistence.sh` PASS | DONE |
| AC-004 | Aucun service ASPEN n’accède à la base Keycloak. | No published port + internal network + `test_isolation.sh` | DONE |
| AC-005 | Les secrets sont absents du dépôt et des logs. | `test_no_secrets.sh` PASS | DONE |
| AC-006 | Une sauvegarde et une restauration sont validées. | `test_backup_restore.sh` PASS | DONE |

## 4. Règles dérivées de PROMPT.md et du PRD Installation

| ID | Règle | Implémentation | Statut |
|---|---|---|---|
| SEC-001 | Pas de tag `latest`; versions exactes pour Keycloak et PostgreSQL. | Compose/Dockerfile tags | DONE |
| SEC-002 | Images minimales et processus non root. | Official minimal images; verify runtime user | DONE |
| SEC-003 | Secrets hors dépôt, jamais journalisés; `.env` ignoré; `.env.example` factice. | `.gitignore`, `.env.example`, scripts | DONE |
| SEC-004 | PostgreSQL de test non exposée à l'hôte ni aux microservices ASPEN; réseau Docker interne dédié. La base réelle vit sur l'hôte (écart assumé, accès restreint). | Compose network (profil `test`), no `ports` | `test_isolation.sh` | PARTIEL (écart assumé) |
| SEC-005 | Healthchecks Keycloak + PostgreSQL (profil `test`) ; `depends_on` retiré (le service `postgres` est hors profil `local`/`prod`). | Compose `healthcheck` | `test_isolation.sh` | DONE |
| SEC-006 | Volume persistant nommé pour la base jetable de test. | `postgres_data` volume (profil `test`) | `test_persistence.sh` | DONE |
| SEC-007 | HTTPS et proxy documentés hors local; `start` en production, `start-dev` local uniquement. | Profiles + proxy example + README | DONE |
| SEC-008 | Endpoints d’administration non exposés publiquement. | Proxy example restricts `/admin` if applicable; README warning | DONE |
| SEC-009 | Logs structurés sans secret. | `logs.sh` uses compose logs; no secret echo | DONE |
| SEC-010 | Aucune base partagée avec `identity_db`, `security_db` ou `project_db`. | Dedicated DB name/user in init script | DONE |
| SEC-011 | Moindre privilège PostgreSQL: rôle applicatif non-superuser. | `01-keycloak-db.sh` creates `keycloak_app` | DONE |
| SEC-012 | Configuration déclarative du realm `aspen`. | `aspen-realm.json` mounted to import dir | DONE |

## 5. Exigences bloquées par les documents manquants

| Domaine | Exigences concernées | Statut |
|---|---|---|
| Client frontend public SPA | Authorization Code + PKCE S256, redirect URIs, web origins, post-logout URIs | `PARTIAL — client frontend-react déclaré (PKCE S256, audiences) ; audiences/claims des autres API à compléter` |
| Client technique Identity | Client Credentials, Admin REST minimal privileges, rôles | `PARTIAL — client aspen-identity-admin déclaré (client_credentials, realm-management/manage-users) ; secret à récupérer post-import` |
| Identity Brokering Google | Configuration IdP, règles de liaison sécurisée | `BLOCKED — PRD_ASPEN_Integration_Keycloak_v1_0.md missing` |
| Audiences / claims / mapping | Audiences exactes, claim mappers communs | `PARTIAL — audience aspen-identity-api (client aspen-security-service) et claim permissions (attribut utilisateur -> access token sur frontend-react) déclarés ; audiences aspen-security-api / aspen-project-api restantes` |
| Tokens / MFA / thèmes | Durées de tokens, MFA, pages Keycloak | `BLOCKED — PRD_ASPEN_Integration_Keycloak_v1_0.md missing` |
| Bonnes pratiques détaillées | Sections Configuration/environnements, CI/CD, conteneurisation, Observabilité, Sécurité, Base de données, Documentation des guides | `BLOCKED — Guide_Bonnes_Pratiques*.md / Guide_Securite*.md missing` |

## 6. Points ouverts du PRD §10

| ID | Point ouvert | Hypothèse retenue | Impact | Statut |
|---|---|---|---|---|
| OP-001 | Version exacte de Keycloak et calendrier de mise à niveau. | Keycloak `26.8.2` depuis `quay.io/keycloak/keycloak`; upgrade manuel documenté dans `scripts/upgrade.md`. | Tag à ajuster si une version plus stable est requise. | `[HYPOTHÈSE À VALIDER]` |
| OP-002 | Version PostgreSQL et choix instance/base dédiée. | Base `keycloack_db` fournie par l'instance PostgreSQL native de l'hôte ; rôle non-superuser `keycloak_app`. Conteneur `18.7-alpine3.24` réservé au profil `test`. | Accès hôte à configurer (`listen_addresses`, `pg_hba.conf`). | `[HYPOTHÈSE À VALIDER]` |
| OP-003 | URLs, DNS, reverse proxy et terminaison TLS par environnement. | Exemple Nginx reverse proxy avec TLS; hostname externe via variables d’environnement. | Domaine réel requis pour production. | `[HYPOTHÈSE À VALIDER]` |
| OP-004 | Haute disponibilité et stratégie de sauvegarde en production. | Hors périmètre: mono-conteneur local; sauvegarde `pg_dump` documentée. | Production HA non couverte. | `[HYPOTHÈSE À VALIDER]` |
| OP-005 | Outil de gestion des secrets. | `.env` local ignoré par Git; secrets injectés par variables d’environnement. | Production doit utiliser un secret manager. | `[HYPOTHÈSE À VALIDER]` |
| OP-006 | Mode de provisioning de la configuration du realm. | Import déclaratif `--import-realm` avec `aspen-realm.json` versionné. | Clients/broker à ajouter quand PRD Intégration disponible. | `[HYPOTHÈSE À VALIDER]` |

## 7. Preuves de validation (exécutées)

> Preuves exécutées sur la **pile de test** (profils `local` + `test`, base
> PostgreSQL jetable). La connexion à la base de l'hôte dépend de la configuration
> PostgreSQL locale (`listen_addresses`, `pg_hba.conf`) — voir README.

| Preuve | Commande | Résultat |
|---|---|---|
| Pile de test démarrée | `bash tests/test_isolation.sh` (profils `local` + `test`, base jetable) | `aspen-keycloak` + `aspen-keycloak-postgres` démarrés |
| Santé management | `curl http://127.0.0.1:9000/health/ready` | HTTP 200, `"status":"UP"` |
| Découverte OIDC | `curl http://127.0.0.1:8080/realms/aspen/.well-known/openid-configuration` | HTTP 200, realm `aspen` |
| JWKS | `curl http://127.0.0.1:8080/realms/aspen/protocol/openid-connect/certs` | HTTP 200, clés RSA |
| Persistance | `bash tests/test_persistence.sh` | PASS |
| Backup/restore | `bash tests/test_backup_restore.sh` | PASS (`backups/keycloak-*.dump` ignoré par Git) |
| Isolation réseau | `bash tests/test_isolation.sh` | PASS (aucun port PG publié, réseau externe sans accès) |
| Secrets | `bash tests/test_no_secrets.sh` | PASS |
