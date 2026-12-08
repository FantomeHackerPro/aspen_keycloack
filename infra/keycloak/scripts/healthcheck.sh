#!/usr/bin/env bash
# Vérifie la santé Keycloak (management 9000) et les endpoints OIDC du realm.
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

BASE_URL="${KEYCLOAK_BASE_URL:-http://127.0.0.1:8080}"
MGMT_URL="${KEYCLOAK_MANAGEMENT_URL:-http://127.0.0.1:9000}"
REALM="${KEYCLOAK_REALM:-aspen}"

check() {
  local url="$1"
  if curl -fsS "$url" >/dev/null; then
    echo "OK   $url"
  else
    echo "FAIL $url"
    return 1
  fi
}

check "$MGMT_URL/health/ready"
check "$BASE_URL/realms/$REALM/.well-known/openid-configuration"
check "$BASE_URL/realms/$REALM/protocol/openid-connect/certs"
