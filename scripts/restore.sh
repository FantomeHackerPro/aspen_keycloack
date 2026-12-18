#!/usr/bin/env bash
# Restaure un dump dans la base LOCALE Keycloak. DESTRUCTIF : recrée la base.
# Usage : RESTORE_CONFIRM=yes ./scripts/restore.sh [fichier.dump[.enc]]
set -euo pipefail
export MSYS_NO_PATHCONV=1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$BASE_DIR"

ENV_FILE="${ENV_FILE:-.env}"
if [ ! -f "$ENV_FILE" ]; then
  ENV_FILE=".env.example"
fi
COMPOSE_ENV_FILE="$ENV_FILE"
if [[ "$ENV_FILE" == /* || "$ENV_FILE" == [A-Za-z]:* ]]; then
  COMPOSE_ENV_FILE="$(cygpath -m "$ENV_FILE" 2>/dev/null || printf '%s' "$ENV_FILE")"
fi
PROFILE="${PROFILE:-local}"
KEYCLOAK_SERVICE="${KEYCLOAK_SERVICE:-keycloak}"
set -a
# shellcheck disable=SC1090
. "$ENV_FILE"
set +a

RESTORE_FILE="${1:-${RESTORE_FILE:-}}"
if [ -z "$RESTORE_FILE" ]; then
  echo "Usage: RESTORE_CONFIRM=yes $0 <fichier.dump[.enc]>" >&2
  exit 2
fi
if [ "${RESTORE_CONFIRM:-}" != "yes" ]; then
  echo "Refus: définissez RESTORE_CONFIRM=yes pour confirmer la restauration destructive." >&2
  exit 2
fi
case "$RESTORE_FILE" in
  /*|[A-Za-z]:*) ;;
  *) RESTORE_FILE="$BASE_DIR/$RESTORE_FILE" ;;
esac
[ -f "$RESTORE_FILE" ] || { echo "Fichier introuvable: $RESTORE_FILE" >&2; exit 1; }

: "${POSTGRES_ADMIN_USER:?POSTGRES_ADMIN_USER manquant dans $ENV_FILE}"
: "${POSTGRES_ADMIN_PASSWORD:?POSTGRES_ADMIN_PASSWORD manquant dans $ENV_FILE}"
: "${KEYCLOAK_DB_NAME:?KEYCLOAK_DB_NAME manquant dans $ENV_FILE}"
: "${KEYCLOAK_DB_USER:?KEYCLOAK_DB_USER manquant dans $ENV_FILE}"

# Cible : le PostgreSQL local de l'hôte (clients psql / pg_restore de l'hôte).
# KEYCLOAK_DB_NAME_OVERRIDE permet aux tests de viser une base de test distincte.
# shellcheck disable=SC1091
. "$SCRIPT_DIR/_pg.sh"
KEYCLOAK_DB_NAME="${KEYCLOAK_DB_NAME_OVERRIDE:-$KEYCLOAK_DB_NAME}"
require_pg_tools psql pg_restore

DUMP_FILE="$RESTORE_FILE"
TMP_DUMP=""
cleanup() { [ -n "$TMP_DUMP" ] && rm -f "$TMP_DUMP" || true; }
trap cleanup EXIT

if [[ "$RESTORE_FILE" == *.enc ]]; then
  : "${BACKUP_ENCRYPTION_PASSPHRASE:?BACKUP_ENCRYPTION_PASSPHRASE requis pour .enc}"
  command -v openssl >/dev/null 2>&1 || { echo "openssl requis pour .enc" >&2; exit 1; }
  TMP_DUMP="$(mktemp)"
  openssl enc -d -aes-256-cbc -pbkdf2 \
    -pass env:BACKUP_ENCRYPTION_PASSPHRASE \
    -in "$RESTORE_FILE" -out "$TMP_DUMP"
  DUMP_FILE="$TMP_DUMP"
fi

echo "Arrêt de Keycloak avant restauration..."
docker compose --env-file "$COMPOSE_ENV_FILE" --profile "$PROFILE" stop "$KEYCLOAK_SERVICE"

echo "Recréation de la base $KEYCLOAK_DB_NAME..."
pg_admin -d postgres -c "DROP DATABASE IF EXISTS \"$KEYCLOAK_DB_NAME\" WITH (FORCE);"
pg_admin -d postgres -c "CREATE DATABASE \"$KEYCLOAK_DB_NAME\" OWNER \"$KEYCLOAK_DB_USER\";"

echo "Restauration pg_restore..."
PGPASSWORD="$KEYCLOAK_DB_PASSWORD" pg_restore -h "$PG_HOST" -p "$PG_PORT" \
  -U "$KEYCLOAK_DB_USER" -d "$KEYCLOAK_DB_NAME" \
  --exit-on-error --no-owner --no-privileges < "$DUMP_FILE"

echo "Redémarrage de Keycloak..."
docker compose --env-file "$COMPOSE_ENV_FILE" --profile "$PROFILE" start "$KEYCLOAK_SERVICE"
echo "Restauration terminée. Vérifiez: scripts/healthcheck.sh"
