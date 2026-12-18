#!/usr/bin/env bash
# Démarre la pile ASPEN Keycloak (profil local par défaut).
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

export ENV_FILE
bash "$SCRIPT_DIR/start-db.sh"

docker compose --env-file "$COMPOSE_ENV_FILE" --profile "$PROFILE" up -d "$@"
