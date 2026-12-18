# ASPEN Keycloak — Infrastructure d'identité

Déploiement reproductible de **Keycloak** adossé à une base **PostgreSQL locale**
(celle de l'hôte) dédiée à Keycloak, isolée des microservices ASPEN
(`identity_db`, `security_db`, `project_db`).

> **Base de données.** Keycloak se connecte **uniquement au PostgreSQL local de
> l'hôte** (base `keycloack_db`, via `host.docker.internal`). **Aucune image ni
> aucun conteneur PostgreSQL n'est utilisé**, ni en local, ni en prod, ni pour
> les tests (les tests utilisent une base `keycloack_db_test` sur la même
> instance locale, créée puis supprimée automatiquement).

> Source : `docs/PRD_ASPEN_Installation_Keycloak_v1_0.md`.
> Les exigences d'intégration (clients, brokering, tokens) restent `BLOCKED` en
> l'absence de `docs/prd/PRD_ASPEN_Integration_Keycloak_v1_0.md` — voir
> `docs/INDEX_EXIGENCES.md` §5.

> Intégration applicative : voir le
> [guide d'intégration Keycloak](docs/INTEGRATION_KEYCLOAK.md) (service de
> sécurité Spring Boot + frontend React).

## Versions épinglées `[HYPOTHÈSE À VALIDER]`

| Composant | Image | Tag |
|---|---|---|
| Keycloak | `quay.io/keycloak/keycloak` (build local `aspen-keycloak-keycloak`) | `26.8.2` |

PostgreSQL n'est pas conteneurisé : sa version est celle de l'instance locale
(clients `psql`, `pg_dump`, `pg_restore` de l'hôte de version compatible).
Aucun tag `latest` n'est utilisé. La montée de version est documentée dans
`scripts/upgrade.md`.

## Arborescence

```
infra/keycloak/
├── docker-compose.yml          # services keycloak (local/prod) uniquement
├── .env.example                # contrat de variables (valeurs factices)
├── keycloak/
│   ├── Dockerfile              # build optimisé + health/metrics
│   ├── healthcheck.sh          # healthcheck /health/ready sur :9000
│   └── realm/aspen-realm.json  # realm déclaratif minimal « aspen »
├── proxy/nginx-keycloak.conf.example  # reverse proxy TLS (profil prod)
├── scripts/                    # init-db/start/stop/logs/healthcheck/backup/restore + _pg.sh + upgrade.md
├── tests/                      # test_persistence, test_backup_restore, test_isolation, test_no_secrets
└── backups/                    # dumps pg_dump (ignorés par Git)
```

## Prérequis

- Docker Engine + Docker Compose v2.
- Git Bash (Windows) ou bash/Linux pour les scripts `scripts/` et `tests/`.
- **Clients PostgreSQL sur l'hôte** (`psql`, `pg_dump`, `pg_restore`) pour
  `init-db.sh`, `backup.sh`, `restore.sh` et les tests.
- **PostgreSQL sur l'hôte** (instance native) avec la base `keycloack_db` et un
  rôle applicatif — voir « Base de données locale » ci-dessous.
- Aucun microservice ASPEN ne doit partager le réseau `aspen-keycloak-internal`.

## Base de données locale (hôte)

Keycloak ne démarre aucune instance PostgreSQL : il se connecte à l'instance
**native** de l'hôte. À préparer une fois :

1. **Base + rôle applicatif.** Le plus simple : `./scripts/init-db.sh` (idempotent,
   utilise `POSTGRES_ADMIN_*` du `.env`). Équivalent manuel, à adapter ; le rôle
   applicatif est non-superuser et propriétaire de la base :

   ```sql
   CREATE ROLE keycloak_app WITH LOGIN PASSWORD 'CHANGE_ME';
   CREATE DATABASE keycloack_db OWNER keycloak_app;
   ```

2. **Écoute réseau**. Le conteneur Keycloak atteint l'hôte via
   `host.docker.internal` (et non `127.0.0.1`). Dans `postgresql.conf` :

   ```
   listen_addresses = '*'
   ```

3. **Autorisation `pg_hba.conf`** pour le sous-réseau Docker (adapter la plage à
   votre installation) :

   ```
   host  keycloack_db  keycloak_app  172.16.0.0/12  scram-sha-256
   ```

   Recharger : `pg_ctl reload` (ou `SELECT pg_reload_conf();`).

4. Renseigner dans `.env` : `KEYCLOAK_DB_NAME=keycloack_db`,
   `KEYCLOAK_DB_USER`, `KEYCLOAK_DB_PASSWORD`, ainsi que `POSTGRES_ADMIN_USER` /
   `POSTGRES_ADMIN_PASSWORD` (superuser utilisé par `init-db.sh`, `restore.sh` et les tests).

## Démarrage rapide (local)

```bash
cd infra/keycloak
cp .env.example .env   # remplacer les valeurs FAKE_* par des secrets locaux
./scripts/start.sh
./scripts/healthcheck.sh
```

Endpoints locaux :

| URL | Usage |
|---|---|
| `http://127.0.0.1:8080` | Keycloak HTTP (bind localhost) |
| `http://127.0.0.1:9000/health/ready` | santé (management, bind localhost) |
| `http://127.0.0.1:8080/realms/aspen/.well-known/openid-configuration` | découverte OIDC |
| `http://127.0.0.1:8080/admin/` | console admin (master realm) |

Le realm `aspen` est importé automatiquement au premier démarrage
(`--import-realm`, volume `./keycloak/realm:/opt/keycloak/data/import:ro`).

**Source unique de vérité (canonique)** : `keycloak/realm/aspen-realm.json`
dans ce dépôt fait autorité pour le realm `aspen` de la plateforme ASPEN
(arbitrage A2, lot L1). Tout autre export de realm (notamment
`aspen-frontend/keycloak/aspen-realm.json`) est un fixture de développement
non autoritatif et ne doit pas être importé en parallèle. Après un import
complet du realm, rejouer `./scripts/post-import-setup.sh` (rôles des comptes
de service non exprimables dans le JSON en Keycloak 26), puis
`./scripts/setup-mfa-flow.sh` (flow `browser-aspen` + MFA privilégié par rôle
`aspen_admin` — les flux d'authentification ne sont pas non plus exprimables
de façon portable dans le JSON realm). Les comptes de démonstration ne font
pas partie du realm canonique : leur provisionnement est traité séparément.

## Profils Compose

| Profil | Service | Commande Keycloak | Usage |
|---|---|---|---|
| `local` (défaut) | `keycloak` | `start-dev` | développement local, HTTP, pas de proxy headers |
| `prod` | `keycloak-prod` | `start` | derrière reverse proxy TLS, `KC_PROXY_HEADERS=xforwarded` |

Ne pas activer `local` et `prod` simultanément : les ports `8080`/`9000` sont
bindés sur `127.0.0.1` et entreraient en conflit.

```bash
PROFILE=prod ./scripts/start.sh      # impose KEYCLOAK_HOSTNAME en https://...
```

## Base de test

Les scripts `tests/` ne touchent jamais la base réelle : ils créent la base
`<KEYCLOAK_DB_NAME>_test` sur le PostgreSQL **local**, y font pointer Keycloak
(`KEYCLOAK_DB_URL` surchargé), puis la suppriment à la fin. Si Keycloak tournait
avant le test, il est remis sur la base réelle. Rien à nettoyer manuellement.

## Contrat d'environnement

Voir `.env.example`. Variables obligatoires (pas de valeur par défaut sûre) :

- `POSTGRES_ADMIN_USER` / `POSTGRES_ADMIN_PASSWORD` — superuser du PostgreSQL local
  (création de la base par `init-db.sh`, récréation par `restore.sh`, bases de test).
- `KEYCLOAK_DB_NAME` / `KEYCLOAK_DB_USER` / `KEYCLOAK_DB_PASSWORD` — base et rôle applicatif non-superuser.
- `KEYCLOAK_ADMIN_USERNAME` / `KEYCLOAK_ADMIN_PASSWORD` — admin Keycloak du realm `master`.
- `KEYCLOAK_HOSTNAME` — requis en `https://` pour le profil `prod`.

Optionnelles (avec valeurs par défaut) : `KEYCLOAK_DB_HOST` (adresse de la base
vue **depuis l'hôte** par les scripts, `localhost`), `KEYCLOAK_DB_PORT` (`5433`,
l'instance PostgreSQL du projet — jamais le `5432` générique de l'hôte),
`KEYCLOAK_DB_URL` (URL JDBC complète pour le conteneur Keycloak) — voir
`.env.example`.

Sauvegardes : `BACKUP_DIR`, `BACKUP_RETENTION_DAYS`, `BACKUP_ENCRYPT`,
`BACKUP_ENCRYPTION_PASSPHRASE`.

`.env` est ignoré par Git ; ne jamais le committer ni afficher ses valeurs.

## Opérations

```bash
./scripts/init-db.sh             # crée rôle + base sur le PostgreSQL local (idempotent)
./scripts/start-db.sh            # démarre le PostgreSQL portable local si arrêté (idempotent)
./scripts/start.sh [--build]     # start-db.sh puis up -d (profil $PROFILE ou local)
./scripts/stop.sh                # stop
./scripts/logs.sh [service]      # logs -f
./scripts/healthcheck.sh         # /health/ready + OIDC discovery + JWKS + base ciblée par le conteneur
./scripts/backup.sh              # pg_dump -Fc vers ./backups (rétention J)
./scripts/restore.sh <dump>      # stop keycloak -> drop/create DB -> pg_restore -> start
```

`start-db.sh` (appelé automatiquement par `start.sh`) démarre l'instance
PostgreSQL **portable** du projet si la base n'écoute pas déjà, à partir de
`PG_BIN_DIR` / `PG_DATA_DIR` / `PG_LOG_FILE` (voir `.env.example`). Laisser ces
variables vides si PostgreSQL est un service hôte géré hors du projet.

`healthcheck.sh` vérifie en outre que le conteneur en cours cible bien la base
`KEYCLOAK_DB_PORT` / `KEYCLOAK_DB_NAME` : un conteneur périmé (recréé avec une
autre URL puis simplement redémarré) est ainsi signalé au lieu de servir une
mauvaise base silencieusement.

`backup.sh` / `restore.sh` ciblent le PostgreSQL **local** (`KEYCLOAK_DB_HOST` /
`KEYCLOAK_DB_PORT`, par défaut `localhost:5433`) avec les clients `pg_dump`,
`pg_restore` et `psql` installés sur l'hôte : aucune image Docker n'est utilisée.

`restore.sh` est **destructif** : il recrée la base `KEYCLOAK_DB_NAME`.
Confirmation requise via `RESTORE_CONFIRM=yes`.

## Sauvegarde / restauration

- Format : `pg_dump` custom (`-Fc`), chiffrable AES-256 via OpenSSL si
  `BACKUP_ENCRYPT=1` (nécessite `BACKUP_ENCRYPTION_PASSPHRASE`).
- Rétention : `BACKUP_RETENTION_DAYS` (défaut 14).
- Les dumps restent dans `infra/keycloak/backups/` (ignoré par Git, `chmod 600`).

## Tests de vérification

```bash
cd infra/keycloak
bash tests/test_isolation.sh        # aucun PostgreSQL conteneurisé, rôle non-superuser, keycloak -> base locale OK
bash tests/test_persistence.sh      # données de la base locale survivent au restart
bash tests/test_backup_restore.sh   # dump -> modif -> restore -> état restauré (base de test)
bash tests/test_no_secrets.sh       # scan secrets fichiers + logs
```

Les tests utilisent une base `<KEYCLOAK_DB_NAME>_test` créée puis supprimée sur
le PostgreSQL local (voir « Base de test ») ; la base réelle n'est jamais modifiée.

## Sécurité — points clés

- **Base de l'hôte (choix assumé).** Keycloak se connecte au PostgreSQL natif,
  donc joignable sur l'hôte — contrairement au PRD (« base dédiée non publiée »).
  Limiter l'accès via `pg_hba.conf` (rôle applicatif non-superuser uniquement).
- Keycloak : ports `8080`/`9000` bindés sur `127.0.0.1` uniquement.
- Management (`:9000`) : health/metrics internes, **ne jamais proxyfier**.
- HTTPS : obligatoire hors local — voir `proxy/nginx-keycloak.conf.example`.
- Secrets : uniquement via `.env` / variables d'environnement ; jamais dans
  Git, les logs ou les arguments de commande.

## Comportement en cas de panne

- **Keycloak indisponible** : les nouvelles authentifications et renouvellements
  de jetons échouent ; les données métier ASPEN ne sont pas corrompues. Les
  sessions existantes expirent selon la durée des jetons.
- **PostgreSQL de l'hôte indisponible** : Keycloak passe en erreur ; aucune perte
  de données si l'instance et la base `keycloack_db` sont intactes. Après
  rétablissement, `./scripts/start.sh` relance Keycloak.

## Limites connues

- Haute disponibilité et sauvegarde externalisée : hors périmètre (mono-conteneur).
- **PostgreSQL non dédié au conteneur** : la base vit sur l'hôte (décision
  produit) ; l'isolation réseau du PRD (§ KCI-009) repose sur `pg_hba.conf`, un
  rôle non-superuser et le test `tests/test_isolation.sh`, plus sur un réseau
  Docker interne.
- Realm partiellement provisionné : clients frontend + techniques
  (`aspen-identity-admin`, `aspen-security-service`) et claim `permissions`
  déclarés ; IdP Google et audiences des autres API restent à compléter selon
  les PRD d'intégration.
- Version Keycloak `26.8.2` et version de l'instance PostgreSQL locale :
  `[HYPOTHÈSE À VALIDER]` (OP-001/OP-002).
