#!/usr/bin/env bash
# Restaure un dump PostgreSQL Keycloak. DESTRUCTIF : remplace la base keycloak.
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
: "${KEYCLOAK_DB_NAME:?KEYCLOAK_DB_NAME manquant dans $ENV_FILE}"
: "${KEYCLOAK_DB_USER:?KEYCLOAK_DB_USER manquant dans $ENV_FILE}"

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
docker compose --env-file "$COMPOSE_ENV_FILE" --profile "$PROFILE" exec -T postgres \
  psql -v ON_ERROR_STOP=1 -U "$POSTGRES_ADMIN_USER" -d postgres \
  -c "DROP DATABASE IF EXISTS \"$KEYCLOAK_DB_NAME\";"
docker compose --env-file "$COMPOSE_ENV_FILE" --profile "$PROFILE" exec -T postgres \
  psql -v ON_ERROR_STOP=1 -U "$POSTGRES_ADMIN_USER" -d postgres \
  -c "CREATE DATABASE \"$KEYCLOAK_DB_NAME\" OWNER \"$KEYCLOAK_DB_USER\";"

echo "Restauration pg_restore..."
docker compose --env-file "$COMPOSE_ENV_FILE" --profile "$PROFILE" exec -T postgres \
  pg_restore -U "$KEYCLOAK_DB_USER" -d "$KEYCLOAK_DB_NAME" \
  --exit-on-error --no-owner --no-privileges < "$DUMP_FILE"

echo "Redémarrage de Keycloak..."
docker compose --env-file "$COMPOSE_ENV_FILE" --profile "$PROFILE" start "$KEYCLOAK_SERVICE"
echo "Restauration terminée. Vérifiez: scripts/healthcheck.sh"
