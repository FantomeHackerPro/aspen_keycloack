#!/usr/bin/env bash
# Vérifie la santé Keycloak (management 9000), les endpoints OIDC du realm, et
# que le conteneur en cours pointe bien sur la base PostgreSQL du projet.
set -euo pipefail
export MSYS_NO_PATHCONV=1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$BASE_DIR"

ENV_FILE="${ENV_FILE:-.env}"
if [ ! -f "$ENV_FILE" ]; then
  ENV_FILE=".env.example"
fi
set -a
# shellcheck disable=SC1090
. "$ENV_FILE"
set +a
COMPOSE_ENV_FILE="$ENV_FILE"
if [[ "$ENV_FILE" == /* || "$ENV_FILE" == [A-Za-z]:* ]]; then
  COMPOSE_ENV_FILE="$(cygpath -m "$ENV_FILE" 2>/dev/null || printf '%s' "$ENV_FILE")"
fi
PROFILE="${PROFILE:-local}"

BASE_URL="${KEYCLOAK_BASE_URL:-http://127.0.0.1:8080}"
MGMT_URL="${KEYCLOAK_MANAGEMENT_URL:-http://127.0.0.1:9000}"
REALM="${KEYCLOAK_REALM:-aspen}"
KEYCLOAK_CONTAINER="${KEYCLOAK_CONTAINER:-aspen-keycloak}"
EXPECTED_DB_PORT="${KEYCLOAK_DB_PORT:-5433}"
EXPECTED_DB_NAME="${KEYCLOAK_DB_NAME:-keycloack_db}"

FAILED=0

check() {
  local url="$1"
  if curl -fsS "$url" >/dev/null; then
    echo "OK   $url"
  else
    echo "FAIL $url"
    FAILED=1
  fi
}

# Garde-fou anti-régression : le conteneur en cours doit viser la base du projet
# (KEYCLOAK_DB_PORT), pas une autre instance PostgreSQL de l'hôte. Un conteneur
# créé avec une autre URL garde son environnement figé après un simple restart
# (y compris le redémarrage auto), d'où ce contrôle explicite.
check_db_target() {
  local actual
  actual="$(docker inspect "$KEYCLOAK_CONTAINER" \
    --format '{{range .Config.Env}}{{println .}}{{end}}' 2>/dev/null \
    | grep '^KC_DB_URL=' | head -n1 || true)"
  if [ -z "$actual" ]; then
    echo "FAIL $KEYCLOAK_CONTAINER absent ou KC_DB_URL introuvable — démarrer : ./scripts/start.sh"
    FAILED=1
    return
  fi
  case "$actual" in
    *":${EXPECTED_DB_PORT}/${EXPECTED_DB_NAME}"*)
      echo "OK   base conteneur = ...:${EXPECTED_DB_PORT}/${EXPECTED_DB_NAME}" ;;
    *)
      echo "FAIL base conteneur inattendue : ${actual#KC_DB_URL=}"
      echo "     attendue : ...:${EXPECTED_DB_PORT}/${EXPECTED_DB_NAME}"
      echo "     recréer  : ./scripts/start.sh"
      FAILED=1 ;;
  esac
}

check "$MGMT_URL/health/ready"
check "$BASE_URL/realms/$REALM/.well-known/openid-configuration"
check "$BASE_URL/realms/$REALM/protocol/openid-connect/certs"
check_db_target

exit "$FAILED"
