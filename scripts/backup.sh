#!/usr/bin/env bash
# Sauvegarde de la base LOCALE Keycloak (pg_dump format custom, outils de l'hôte) vers BACKUP_DIR.
# Aucun secret n'est affiché. BACKUP_ENCRYPT=1 active un chiffrement OpenSSL
# avec BACKUP_ENCRYPTION_PASSPHRASE fournie par l'environnement.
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
set -a
# shellcheck disable=SC1090
. "$ENV_FILE"
set +a

BACKUP_DIR="${BACKUP_DIR:-./backups}"
case "$BACKUP_DIR" in
  /*|[A-Za-z]:*) ;;
  *) BACKUP_DIR="$BASE_DIR/$BACKUP_DIR" ;;
esac
BACKUP_RETENTION_DAYS="${BACKUP_RETENTION_DAYS:-14}"
BACKUP_ENCRYPT="${BACKUP_ENCRYPT:-0}"

# Cible : le PostgreSQL local de l'hôte (clients pg_dump installés sur l'hôte).
# KEYCLOAK_DB_NAME_OVERRIDE permet aux tests de viser une base de test distincte.
# shellcheck disable=SC1091
. "$SCRIPT_DIR/_pg.sh"
KEYCLOAK_DB_NAME="${KEYCLOAK_DB_NAME_OVERRIDE:-${KEYCLOAK_DB_NAME:-}}"

: "${KEYCLOAK_DB_NAME:?KEYCLOAK_DB_NAME manquant dans $ENV_FILE}"
: "${KEYCLOAK_DB_USER:?KEYCLOAK_DB_USER manquant dans $ENV_FILE}"
: "${KEYCLOAK_DB_PASSWORD:?KEYCLOAK_DB_PASSWORD manquant dans $ENV_FILE}"

require_pg_tools pg_dump

mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR" 2>/dev/null || true

STAMP="$(date +%Y%m%d-%H%M%S)"
if [ "$BACKUP_ENCRYPT" = "1" ]; then
  : "${BACKUP_ENCRYPTION_PASSPHRASE:?BACKUP_ENCRYPTION_PASSPHRASE requis si BACKUP_ENCRYPT=1}"
  command -v openssl >/dev/null 2>&1 || { echo "openssl requis pour BACKUP_ENCRYPT=1" >&2; exit 1; }
  BACKUP_FILE="$BACKUP_DIR/keycloak-$STAMP.dump.enc"
else
  BACKUP_FILE="$BACKUP_DIR/keycloak-$STAMP.dump"
fi
TMP_DUMP="$(mktemp)"
trap 'rm -f "$TMP_DUMP"' EXIT

PGPASSWORD="$KEYCLOAK_DB_PASSWORD" pg_dump -h "$PG_HOST" -p "$PG_PORT" \
  -U "$KEYCLOAK_DB_USER" -d "$KEYCLOAK_DB_NAME" -Fc > "$TMP_DUMP"

if [ "$BACKUP_ENCRYPT" = "1" ]; then
  openssl enc -aes-256-cbc -pbkdf2 -salt \
    -pass env:BACKUP_ENCRYPTION_PASSPHRASE \
    -in "$TMP_DUMP" -out "$BACKUP_FILE"
else
  mv "$TMP_DUMP" "$BACKUP_FILE"
fi
chmod 600 "$BACKUP_FILE"

# Rétention configurable : supprime les dumps plus vieux que BACKUP_RETENTION_DAYS.
if [ "$BACKUP_RETENTION_DAYS" -gt 0 ] 2>/dev/null; then
  find "$BACKUP_DIR" -type f \
    \( -name 'keycloak-*.dump' -o -name 'keycloak-*.dump.enc' \) \
    -mtime +"$BACKUP_RETENTION_DAYS" -delete 2>/dev/null || true
fi

echo "Backup created: $BACKUP_FILE"
