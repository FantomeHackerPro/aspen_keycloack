#!/usr/bin/env bash
# Socle commun des tests. Aucune image PostgreSQL : les tests utilisent une base
# de TEST distincte (<KEYCLOAK_DB_NAME>_test) créée puis supprimée sur le
# PostgreSQL LOCAL de l'hôte. La base réelle de Keycloak n'est jamais modifiée.
# Prérequis : psql / pg_dump / pg_restore sur l'hôte, Docker Compose v2, curl.
export MSYS_NO_PATHCONV=1

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(cd "$TESTS_DIR/.." && pwd)"
cd "$BASE_DIR"

ENV_FILE="${ENV_FILE:-.env}"
[ -f "$ENV_FILE" ] || ENV_FILE=".env.example"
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
# shellcheck disable=SC1091
. "$BASE_DIR/scripts/_pg.sh"

: "${POSTGRES_ADMIN_USER:?POSTGRES_ADMIN_USER manquant dans $ENV_FILE}"
: "${POSTGRES_ADMIN_PASSWORD:?POSTGRES_ADMIN_PASSWORD manquant dans $ENV_FILE}"
: "${KEYCLOAK_DB_NAME:?KEYCLOAK_DB_NAME manquant dans $ENV_FILE}"
: "${KEYCLOAK_DB_USER:?KEYCLOAK_DB_USER manquant dans $ENV_FILE}"
: "${KEYCLOAK_DB_PASSWORD:?KEYCLOAK_DB_PASSWORD manquant dans $ENV_FILE}"

require_pg_tools psql

TEST_DB="${KEYCLOAK_DB_NAME}_test"
COMPOSE=(docker compose --env-file "$COMPOSE_ENV_FILE" --profile "$PROFILE")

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

keycloak_was_running() {
  [ "$(docker inspect -f '{{.State.Running}}' "$KEYCLOAK_CONTAINER" 2>/dev/null || echo false)" = "true" ]
}

# Démarre Keycloak sur la base de TEST (recréée vide : le realm est réimporté).
start_keycloak_on_test_db() {
  WAS_RUNNING=false
  keycloak_was_running && WAS_RUNNING=true
  pg_ensure_role_and_db "$KEYCLOAK_DB_NAME"      # rôle applicatif (si absent)
  pg_admin -d postgres -c "DROP DATABASE IF EXISTS \"$TEST_DB\" WITH (FORCE);"
  pg_admin -d postgres -c "CREATE DATABASE \"$TEST_DB\" OWNER \"$KEYCLOAK_DB_USER\";"
  export KEYCLOAK_DB_URL="jdbc:postgresql://host.docker.internal:${PG_PORT}/${TEST_DB}"
  "${COMPOSE[@]}" up -d --force-recreate "$KEYCLOAK_SERVICE"
  wait_container_healthy "$KEYCLOAK_CONTAINER"
  wait_http "http://127.0.0.1:9000/health/ready"
}

# Nettoyage : supprime la base de test ; ramène Keycloak sur la base réelle s'il tournait.
cleanup_test_db() {
  set +e
  "${COMPOSE[@]}" stop "$KEYCLOAK_SERVICE" >/dev/null 2>&1
  pg_admin -d postgres -c "DROP DATABASE IF EXISTS \"$TEST_DB\" WITH (FORCE);" >/dev/null 2>&1
  unset KEYCLOAK_DB_URL
  if [ "${WAS_RUNNING:-false}" = "true" ]; then
    "${COMPOSE[@]}" up -d --force-recreate "$KEYCLOAK_SERVICE" >/dev/null 2>&1
  fi
}

# psql sur la base de test, avec le rôle applicatif.
psql_test() { pg_app -d "$TEST_DB" "$@"; }
