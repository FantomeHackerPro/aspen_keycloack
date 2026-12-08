# ASPEN Keycloak — Infrastructure d'identité

Déploiement reproductible de **Keycloak** avec une instance **PostgreSQL dédiée**,
isolée des microservices ASPEN (`identity_db`, `security_db`, `project_db`).

> Source : `docs/PRD_ASPEN_Installation_Keycloak_v1_0.md`.
> Les exigences d'intégration (clients, brokering, tokens) restent `BLOCKED` en
> l'absence de `docs/prd/PRD_ASPEN_Integration_Keycloak_v1_0.md` — voir
> `docs/INDEX_EXIGENCES.md` §5.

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
├── docker-compose.yml          # services postgres + keycloak (profils local/prod)
├── .env.example                # contrat de variables (valeurs factices)
├── postgres/
│   ├── Dockerfile              # postgres:18.7-alpine3.24 + init DB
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
- Aucun microservice ASPEN ne doit partager le réseau `aspen-keycloak-internal`.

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

Ne pas activer les deux profils simultanément : les ports `8080`/`9000` sont
bindés sur `127.0.0.1` et entreraient en conflit.

```bash
PROFILE=prod ./scripts/start.sh      # impose KEYCLOAK_HOSTNAME en https://...
```

## Contrat d'environnement

Voir `.env.example`. Variables obligatoires (pas de valeur par défaut sûre) :

- `POSTGRES_ADMIN_USER` / `POSTGRES_ADMIN_PASSWORD` — bootstrap superuser PostgreSQL (init uniquement).
- `KEYCLOAK_DB_NAME` / `KEYCLOAK_DB_USER` / `KEYCLOAK_DB_PASSWORD` — base et rôle applicatif non-superuser.
- `KEYCLOAK_ADMIN_USERNAME` / `KEYCLOAK_ADMIN_PASSWORD` — admin Keycloak du realm `master`.
- `KEYCLOAK_HOSTNAME` — requis en `https://` pour le profil `prod`.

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

`restore.sh` est **destructif** : il recrée la base `keycloak`. Confirmation
requise via `RESTORE_CONFIRM=yes`.

## Sauvegarde / restauration

- Format : `pg_dump` custom (`-Fc`), chiffrable AES-256 via OpenSSL si
  `BACKUP_ENCRYPT=1` (nécessite `BACKUP_ENCRYPTION_PASSPHRASE`).
- Rétention : `BACKUP_RETENTION_DAYS` (défaut 14).
- Les dumps restent dans `infra/keycloak/backups/` (ignoré par Git, `chmod 600`).

## Tests de vérification

```bash
cd infra/keycloak
bash tests/test_isolation.sh        # PG non publié, réseau interne, keycloak->postgres OK
bash tests/test_persistence.sh      # données survivent au restart
bash tests/test_backup_restore.sh   # dump -> modif -> restore -> état restauré
bash tests/test_no_secrets.sh       # scan secrets fichiers + logs
```

Tous les tests ont été exécutés avec succès sur la pile locale.

## Sécurité — points clés

- PostgreSQL : **aucun port publié** sur l'hôte ; joignable uniquement sur le
  réseau interne `aspen-keycloak-internal` ; rôle applicatif `keycloak_app`
  non-superuser créé par `postgres/init/01-keycloak-db.sh`.
- Keycloak : ports `8080`/`9000` bindés sur `127.0.0.1` uniquement.
- Management (`:9000`) : health/metrics internes, **ne jamais proxyfier**.
- HTTPS : obligatoire hors local — voir `proxy/nginx-keycloak.conf.example`.
  L'exemple restreint les chemins d'administration ; à adapter au domaine réel.
- Secrets : uniquement via `.env` / variables d'environnement ; jamais dans
  Git, les logs ou les arguments de commande.

## Comportement en cas de panne

- **Keycloak indisponible** : les nouvelles authentifications et renouvellements
  de jetons échouent ; les données métier ASPEN ne sont pas corrompues. Les
  sessions existantes expirent selon la durée des jetons.
- **PostgreSQL indisponible** : Keycloak passe en erreur ; aucune perte de
  données si le volume `postgres_data` est intact. Redémarrage :
  `./scripts/start.sh` (healthcheck `depends_on` garantit l'ordre).

## Limites connues

- Haie disponibilité et sauvegarde externalisée : hors périmètre (mono-conteneur).
- Realm minimal : clients, IdP Google, audiences/claims non configurés —
  `BLOCKED` en attente du PRD d'intégration.
- Versions `26.8.2` / `18.7-alpine3.24` : `[HYPOTHÈSE À VALIDER]` (OP-001/OP-002).
