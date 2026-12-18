# Procédure de mise à niveau Keycloak

> `[HYPOTHÈSE À VALIDER]` : calendrier de mise à niveau et version cible non fixés par le PRD.

## Principe

1. Sauvegarder PostgreSQL avant tout changement.
2. Changer les versions épinglées dans `docker-compose.yml` / `keycloak/Dockerfile`.
3. Reconstruire et redémarrer.
4. Vérifier santé, realm `aspen`, OIDC discovery et JWKS.
5. En cas d'échec, restaurer l'image précédente et la base sauvegardée.

## Étapes

```bash
cd infra/keycloak
cp .env.example .env   # adapter les secrets
./scripts/backup.sh
```

Modifier les tags :

- `infra/keycloak/docker-compose.yml` : tag de l'image `aspen-keycloak-keycloak:<version>`
- `infra/keycloak/keycloak/Dockerfile` : `FROM quay.io/keycloak/keycloak:<version>`

Puis :

```bash
./scripts/start.sh --build
./scripts/healthcheck.sh
```

## Mise à niveau PostgreSQL (instance locale)

PostgreSQL n'est pas conteneurisé : il se met à jour avec l'outillage du système
hôte (paquet, installeur, `pg_upgrade`). Une montée de version majeure doit être
préparée hors ligne : `./scripts/backup.sh`, arrêt de Keycloak, mise à niveau,
`./scripts/restore.sh` de test sur une copie. Vérifier ensuite que les clients
`psql` / `pg_dump` / `pg_restore` de l'hôte restent compatibles avec le serveur.

## Retour arrière

1. Arrêter Keycloak : `./scripts/stop.sh`
2. Restaurer le dump : `RESTORE_CONFIRM=yes ./scripts/restore.sh backups/keycloak-<stamp>.dump`
3. Revenir aux tags précédents dans Compose/Dockerfile.
4. `./scripts/start.sh --build` puis `./scripts/healthcheck.sh`.

## Points de contrôle

- `docker compose ps` : les deux services `healthy`.
- `curl http://127.0.0.1:9000/health/ready` → `"status":"UP"`.
- `curl http://127.0.0.1:8080/realms/aspen/.well-known/openid-configuration` → HTTP 200.
- `curl http://127.0.0.1:8080/realms/aspen/protocol/openid-connect/certs` → JWKS HTTP 200.
