#!/usr/bin/env bash
# Vérifie backup -> modification -> restore -> état restauré.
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
KEYCLOAK_CONTAINER="${KEYCLOAK_CONTAINER:-aspen-keycloak}"
set -a
# shellcheck disable=SC1090
. "$ENV_FILE"
set +a

COMPOSE=(docker compose --env-file "$COMPOSE_ENV_FILE" --profile "$PROFILE")
TABLE="aspen_restore_test"
BEFORE="before-restore-$(date +%s)"
AFTER="after-backup-$(date +%s)"

psql_keycloak() {
  "${COMPOSE[@]}" exec -T postgres \
    psql -v ON_ERROR_STOP=1 -U "$KEYCLOAK_DB_USER" -d "$KEYCLOAK_DB_NAME" "$@"
}

wait_container_healthy() {
  local name="$1" status="" i
  for i in $(seq 1 90); do
    status="$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' "$name" 2>/dev/null || true)"
    [ "$status" = "healthy" ] && return 0
    sleep 2
  done
  echo "Container $name not healthy (status=$status)" >&2
  return 1
}

wait_http() {
  local url="$1" i
  for i in $(seq 1 90); do
    curl -fsS "$url" >/dev/null 2>&1 && return 0
    sleep 2
  done
  echo "Endpoint not ready: $url" >&2
  return 1
}

echo "Préparation de l'état à sauvegarder..."
"${COMPOSE[@]}" up -d
wait_container_healthy aspen-keycloak-postgres
wait_container_healthy "$KEYCLOAK_CONTAINER"
psql_keycloak -c "CREATE TABLE IF NOT EXISTS $TABLE(marker text);"
psql_keycloak -c "INSERT INTO $TABLE(marker) VALUES ('$BEFORE');"

echo "Création de la sauvegarde..."
BACKUP_OUT="$(ENV_FILE="$ENV_FILE" PROFILE="$PROFILE" "$BASE_DIR/scripts/backup.sh")"
echo "$BACKUP_OUT"
BACKUP_FILE="${BACKUP_OUT##*Backup created: }"
[ -f "$BACKUP_FILE" ] || { echo "Backup introuvable: $BACKUP_FILE" >&2; exit 1; }

echo "Modification post-sauvegarde..."
psql_keycloak -c "INSERT INTO $TABLE(marker) VALUES ('$AFTER');"

echo "Restauration de $BACKUP_FILE..."
ENV_FILE="$ENV_FILE" PROFILE="$PROFILE" KEYCLOAK_SERVICE="$KEYCLOAK_SERVICE" \
  RESTORE_CONFIRM=yes "$BASE_DIR/scripts/restore.sh" "$BACKUP_FILE"

wait_container_healthy aspen-keycloak-postgres
wait_container_healthy "$KEYCLOAK_CONTAINER"
wait_http "http://127.0.0.1:9000/health/ready"

echo "Vérification de l'état restauré..."
COUNT_BEFORE="$(psql_keycloak -t -A -c "SELECT COUNT(*) FROM $TABLE WHERE marker='$BEFORE';")"
COUNT_AFTER="$(psql_keycloak -t -A -c "SELECT COUNT(*) FROM $TABLE WHERE marker='$AFTER';")"
[ "$COUNT_BEFORE" -ge 1 ] || { echo "Marqueur avant restauration absent" >&2; exit 1; }
[ "$COUNT_AFTER" -eq 0 ] || { echo "État post-sauvegarde toujours présent" >&2; exit 1; }

psql_keycloak -c "DROP TABLE IF EXISTS $TABLE;"
echo "PASS: backup et restauration validés."
