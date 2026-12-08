#!/usr/bin/env bash
# Vérifie que PostgreSQL Keycloak n'est pas exposé sur l'hôte ni joignable
# depuis un réseau Docker sans rapport.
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
COMPOSE=(docker compose --env-file "$COMPOSE_ENV_FILE" --profile "$PROFILE")
PG_CONTAINER="aspen-keycloak-postgres"

echo "Vérification: aucun port PostgreSQL publié sur l'hôte..."
PORT_BINDINGS="$(docker inspect -f '{{json .HostConfig.PortBindings}}' "$PG_CONTAINER")"
if printf '%s' "$PORT_BINDINGS" | grep -q '5432'; then
  echo "FAIL: port PostgreSQL publié: $PORT_BINDINGS" >&2
  exit 1
fi
echo "OK: PortBindings=$PORT_BINDINGS"

echo "Vérification: aucune publication de port pour le conteneur PostgreSQL..."
PUBLISHED="$(docker port "$PG_CONTAINER" 2>/dev/null || true)"
if [ -n "$PUBLISHED" ]; then
  echo "FAIL: ports publiés pour $PG_CONTAINER: $PUBLISHED" >&2
  exit 1
fi
echo "OK: docker port $PG_CONTAINER est vide"

echo "Vérification: PostgreSQL non joignable depuis un réseau Docker externe..."
set +e
OUT="$(docker run --rm postgres:18.7-alpine3.24 pg_isready -h postgres -p 5432 -t 3 2>&1)"
RC=$?
set -e
if [ $RC -eq 0 ]; then
  echo "FAIL: un conteneur externe a joint PostgreSQL: $OUT" >&2
  exit 1
fi
echo "OK: réseau externe ne joint pas PostgreSQL ($OUT)"

echo "Vérification: PostgreSQL joignable depuis Keycloak sur le réseau interne..."
"${COMPOSE[@]}" exec -T keycloak bash -c 'exec 3<>/dev/tcp/postgres/5432' && \
  echo "OK: keycloak -> postgres:5432" || { echo "FAIL: keycloak ne joint pas postgres" >&2; exit 1; }

echo "PASS: isolation PostgreSQL validée."
