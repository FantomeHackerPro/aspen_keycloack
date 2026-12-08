#!/usr/bin/env bash
# Vérifie que les données PostgreSQL Keycloak survivent à un redémarrage.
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
KEYCLOAK_CONTAINER="${KEYCLOAK_CONTAINER:-aspen-keycloak}"
set -a
# shellcheck disable=SC1090
. "$ENV_FILE"
set +a

COMPOSE=(docker compose --env-file "$COMPOSE_ENV_FILE" --profile "$PROFILE")
MARKER="persistence-$(date +%s)"
TABLE="aspen_persistence_test"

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

echo "Démarrage de la pile si nécessaire..."
"${COMPOSE[@]}" up -d
wait_container_healthy aspen-keycloak-postgres
wait_container_healthy "$KEYCLOAK_CONTAINER"
wait_http "http://127.0.0.1:9000/health/ready"

echo "Création du marqueur $MARKER..."
psql_keycloak -c "CREATE TABLE IF NOT EXISTS $TABLE(marker text);"
psql_keycloak -c "INSERT INTO $TABLE(marker) VALUES ('$MARKER');"

echo "Redémarrage des conteneurs..."
"${COMPOSE[@]}" restart
wait_container_healthy aspen-keycloak-postgres
wait_container_healthy "$KEYCLOAK_CONTAINER"
wait_http "http://127.0.0.1:9000/health/ready"

echo "Vérification après redémarrage..."
FOUND="$(psql_keycloak -t -A -c "SELECT marker FROM $TABLE WHERE marker='$MARKER' ORDER BY ctid DESC LIMIT 1;")"
[ "$FOUND" = "$MARKER" ] || { echo "Marqueur absent après redémarrage" >&2; exit 1; }

psql_keycloak -c "DROP TABLE IF EXISTS $TABLE;"
echo "PASS: les données ont survécu au redémarrage."
