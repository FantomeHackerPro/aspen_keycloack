#!/usr/bin/env bash
# Vérifie backup -> modification -> restore -> état restauré, sur une base de TEST
# du PostgreSQL local (la base réelle de Keycloak n'est pas touchée).
set -euo pipefail
# shellcheck disable=SC1091
. "$(dirname "${BASH_SOURCE[0]}")/_common.sh"
require_pg_tools pg_dump pg_restore

BACKUP_FILE=""
cleanup() { [ -n "$BACKUP_FILE" ] && rm -f "$BACKUP_FILE"; cleanup_test_db; }
trap cleanup EXIT

TABLE="aspen_restore_test"
BEFORE="before-restore-$(date +%s)"
AFTER="after-backup-$(date +%s)"
export KEYCLOAK_DB_NAME_OVERRIDE="$TEST_DB"   # scripts backup.sh / restore.sh -> base de test

echo "Préparation de l'état à sauvegarder (base $TEST_DB)..."
start_keycloak_on_test_db
psql_test -c "CREATE TABLE IF NOT EXISTS $TABLE(marker text);"
psql_test -c "INSERT INTO $TABLE(marker) VALUES ('$BEFORE');"

echo "Création de la sauvegarde..."
BACKUP_OUT="$(ENV_FILE="$ENV_FILE" PROFILE="$PROFILE" "$BASE_DIR/scripts/backup.sh")"
echo "$BACKUP_OUT"
BACKUP_FILE="${BACKUP_OUT##*Backup created: }"
[ -f "$BACKUP_FILE" ] || { echo "Backup introuvable: $BACKUP_FILE" >&2; exit 1; }

echo "Modification post-sauvegarde..."
psql_test -c "INSERT INTO $TABLE(marker) VALUES ('$AFTER');"

echo "Restauration de $BACKUP_FILE..."
ENV_FILE="$ENV_FILE" PROFILE="$PROFILE" KEYCLOAK_SERVICE="$KEYCLOAK_SERVICE" \
  RESTORE_CONFIRM=yes "$BASE_DIR/scripts/restore.sh" "$BACKUP_FILE"

wait_container_healthy "$KEYCLOAK_CONTAINER"
wait_http "http://127.0.0.1:9000/health/ready"

echo "Vérification de l'état restauré..."
COUNT_BEFORE="$(psql_test -t -A -c "SELECT COUNT(*) FROM $TABLE WHERE marker='$BEFORE';")"
COUNT_AFTER="$(psql_test -t -A -c "SELECT COUNT(*) FROM $TABLE WHERE marker='$AFTER';")"
[ "$COUNT_BEFORE" -ge 1 ] || { echo "Marqueur avant restauration absent" >&2; exit 1; }
[ "$COUNT_AFTER" -eq 0 ] || { echo "État post-sauvegarde toujours présent" >&2; exit 1; }
echo "PASS: backup et restauration validés."
