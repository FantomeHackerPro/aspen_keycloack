#!/usr/bin/env bash
# Prépare la base LOCALE de Keycloak sur le PostgreSQL de l'hôte (idempotent) :
# crée le rôle applicatif non-superuser puis la base qui lui appartient.
# Usage : ./scripts/init-db.sh        (nécessite psql sur l'hôte et .env renseigné)
set -euo pipefail
export MSYS_NO_PATHCONV=1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$BASE_DIR"

ENV_FILE="${ENV_FILE:-.env}"
[ -f "$ENV_FILE" ] || ENV_FILE=".env.example"
set -a
# shellcheck disable=SC1090
. "$ENV_FILE"
set +a
# shellcheck disable=SC1091
. "$SCRIPT_DIR/_pg.sh"

: "${POSTGRES_ADMIN_USER:?POSTGRES_ADMIN_USER manquant dans $ENV_FILE}"
: "${POSTGRES_ADMIN_PASSWORD:?POSTGRES_ADMIN_PASSWORD manquant dans $ENV_FILE}"
: "${KEYCLOAK_DB_NAME:?KEYCLOAK_DB_NAME manquant dans $ENV_FILE}"
: "${KEYCLOAK_DB_USER:?KEYCLOAK_DB_USER manquant dans $ENV_FILE}"
: "${KEYCLOAK_DB_PASSWORD:?KEYCLOAK_DB_PASSWORD manquant dans $ENV_FILE}"

require_pg_tools psql
pg_ensure_role_and_db "$KEYCLOAK_DB_NAME"
echo "Base locale prête : $KEYCLOAK_DB_NAME (propriétaire $KEYCLOAK_DB_USER) sur $PG_HOST:$PG_PORT"
