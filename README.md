# ASPEN Keycloak — Infrastructure d'identité

Déploiement reproductible de **Keycloak** adossé à un **PostgreSQL** dédié à
Keycloak, isolé des microservices ASPEN (`identity_db`, `security_db`,
`project_db`).

> **Base de données.** Par défaut, Keycloak se connecte au **PostgreSQL de l'hôte**
> (base `keycloack_db`, via `host.docker.internal`). Un PostgreSQL **jetable**
> reste disponible sous le profil Compose `test` pour les tests d'intégration ;
> il est supprimé manuellement après usage.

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
| PostgreSQL | `postgres` (build local `aspen-keycloak-postgres`) | `18.7-alpine3.24` |

Aucun tag `latest` n'est utilisé. La montée de version est documentée dans
`scripts/upgrade.md`.

## Arborescence

```
infra/keycloak/
├── docker-compose.yml          # services keycloak (local/prod) + postgres jetable (test)
├── .env.example                # contrat de variables (valeurs factices)
├── postgres/
│   ├── Dockerfile              # postgres:18.7-alpine3.24 + init DB (profil test)
│   └── init/01-keycloak-db.sh  # crée le rôle non-superuser keycloak_app
├── keycloak/
│   ├── Dockerfile              # build optimisé + health/metrics
│   ├── healthcheck.sh          # healthcheck /health/ready sur :9000
│   └── realm/aspen-realm.json  # realm déclaratif minimal « aspen »
├── proxy/nginx-keycloak.conf.example  # reverse proxy TLS (profil prod)
├── scripts/                    # start/stop/logs/healthcheck/backup/restore + upgrade.md
├── tests/                      # test_persistence, test_backup_restore, test_isolation, test_no_secrets
└── backups/                    # dumps pg_dump (ignorés par Git)
```

## Prérequis

- Docker Engine + Docker Compose v2.
- Git Bash (Windows) ou bash/Linux pour les scripts `scripts/` et `tests/`.
- **PostgreSQL sur l'hôte** (instance native) avec la base `keycloack_db` et un
  rôle applicatif — voir « Base de données locale » ci-dessous.
- Aucun microservice ASPEN ne doit partager le réseau `aspen-keycloak-internal`.

## Base de données locale (hôte)

Keycloak ne crée plus d'instance PostgreSQL persistante : il se connecte à
l'instance **native** de l'hôte. À préparer une fois :

1. **Base + rôle applicatif** (exemple, à adapter). Le rôle applicatif est
   non-superuser et propriétaire de la base :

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
   `POSTGRES_ADMIN_PASSWORD` (superuser utilisé par `restore.sh`).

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

## Profils Compose

| Profil | Service | Commande Keycloak | Usage |
|---|---|---|---|
| `local` (défaut) | `keycloak` | `start-dev` | développement local, HTTP, pas de proxy headers |
| `prod` | `keycloak-prod` | `start` | derrière reverse proxy TLS, `KC_PROXY_HEADERS=xforwarded` |
| `test` | `postgres` | — | PostgreSQL **jetable** pour les tests d'intégration |

Ne pas activer `local` et `prod` simultanément : les ports `8080`/`9000` sont
bindés sur `127.0.0.1` et entreraient en conflit.

```bash
PROFILE=prod ./scripts/start.sh      # impose KEYCLOAK_HOSTNAME en https://...
```

Le profil `test` n'est jamais démarré par `start.sh` (qui n'active que
`local`/`prod`). Les tests l'activent explicitement et **surchargent**
`KEYCLOAK_DB_URL` pour pointer vers le conteneur jetable.

## Démarrage / arrêt de la base jetable de test

```bash
# Créer (ou recréer) le PostgreSQL jetable + la pile Keycloak
docker compose --profile local --profile test up -d

# ... tests ...

# Tout supprimer (conteneur + volume de données)
docker compose --profile test down -v
```

## Contrat d'environnement

Voir `.env.example`. Variables obligatoires (pas de valeur par défaut sûre) :

- `POSTGRES_ADMIN_USER` / `POSTGRES_ADMIN_PASSWORD` — superuser PostgreSQL
  (bootstrap du conteneur `test` et récréation de base par `restore.sh`).
- `KEYCLOAK_DB_NAME` / `KEYCLOAK_DB_USER` / `KEYCLOAK_DB_PASSWORD` — base et rôle applicatif non-superuser.
- `KEYCLOAK_ADMIN_USERNAME` / `KEYCLOAK_ADMIN_PASSWORD` — admin Keycloak du realm `master`.
- `KEYCLOAK_HOSTNAME` — requis en `https://` pour le profil `prod`.

Optionnelles (avec valeurs par défaut) : `KEYCLOAK_DB_HOST`
(`host.docker.internal`), `KEYCLOAK_DB_PORT` (`5432`), `KEYCLOAK_DB_URL`
(URL JDBC complète) — voir `.env.example`.

Sauvegardes : `BACKUP_DIR`, `BACKUP_RETENTION_DAYS`, `BACKUP_ENCRYPT`,
`BACKUP_ENCRYPTION_PASSPHRASE`.

`.env` est ignoré par Git ; ne jamais le committer ni afficher ses valeurs.

## Opérations

```bash
./scripts/start.sh [--build]     # up -d (profil $PROFILE ou local)
./scripts/stop.sh                # stop
./scripts/logs.sh [service]      # logs -f
./scripts/healthcheck.sh         # /health/ready + OIDC discovery + JWKS
./scripts/backup.sh              # pg_dump -Fc vers ./backups (rétention J)
./scripts/restore.sh <dump>      # stop keycloak -> drop/create DB -> pg_restore -> start
```

`backup.sh` / `restore.sh` ciblent le PostgreSQL défini par `KEYCLOAK_DB_HOST` /
`KEYCLOAK_DB_PORT` (par défaut l'hôte) via un **client Docker jetable**
(`postgres:18.7-alpine3.24`) : aucun outil PostgreSQL n'est requis sur l'hôte.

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
bash tests/test_isolation.sh        # PG test non publié, réseau interne, keycloak->postgres OK
bash tests/test_persistence.sh      # données survivent au restart
bash tests/test_backup_restore.sh   # dump -> modif -> restore -> état restauré
bash tests/test_no_secrets.sh       # scan secrets fichiers + logs
```

Les tests activent le profil `test` et **surchargent** `KEYCLOAK_DB_URL` pour
utiliser le PostgreSQL jetable (jamais la base de l'hôte). Nettoyage :

```bash
docker compose --profile test down -v
```

## Sécurité — points clés

- **Base de l'hôte (écart assumé).** Keycloak se connecte au PostgreSQL natif,
  donc joignable sur l'hôte — contrairement au PRD (« base dédiée non publiée »).
  Limiter l'accès via `pg_hba.conf` (rôle applicatif non-superuser uniquement).
- **Base jetable de test** : aucun port publié, joignable uniquement sur le
  réseau interne `aspen-keycloak-internal`.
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
  produit) ; l'isolation réseau du PRD (§ KCI-009) n'est plus garantie pour la
  base réelle, seulement pour la base jetable de test.
- Realm partiellement provisionné : clients frontend + techniques
  (`aspen-identity-admin`, `aspen-security-service`) et claim `permissions`
  déclarés ; IdP Google et audiences des autres API restent à compléter selon
  les PRD d'intégration.
- Versions `26.8.2` / `18.7-alpine3.24` : `[HYPOTHÈSE À VALIDER]` (OP-001/OP-002).
