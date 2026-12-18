#!/usr/bin/env bash
# Démarre le PostgreSQL LOCAL du projet s'il n'écoute pas déjà.
# Instance portable (hors Docker) décrite par PG_BIN_DIR (binaires) et
# PG_DATA_DIR (données) : aucun service Windows n'est installé. Idempotent :
# sans effet si la base répond déjà, ou si PG_DATA_DIR n'est pas configuré
# (PostgreSQL alors géré hors du projet).
set -euo pipefail
export MSYS_NO_PATHCONV=1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$BASE_DIR"

ENV_FILE="${ENV_FILE:-.env}"
[ -f "$ENV_FILE" ] || ENV_FILE=".env.example"
set -a
# shellcheck disable=SC1090
. "$ENV_FILE"
set +a
# shellcheck disable=SC1091
. "$SCRIPT_DIR/_pg.sh"   # PG_HOST / PG_PORT + PG_BIN_DIR ajouté au PATH

PG_DATA_DIR="${PG_DATA_DIR:-}"
PG_LOG_FILE="${PG_LOG_FILE:-}"

ready() {
  command -v pg_isready >/dev/null 2>&1 || return 1
  pg_isready -q -h "$PG_HOST" -p "$PG_PORT"
}

if ready; then
  echo "PostgreSQL déjà démarré ($PG_HOST:$PG_PORT)"
  exit 0
fi

if [ -z "$PG_DATA_DIR" ]; then
  echo "PostgreSQL injoignable sur $PG_HOST:$PG_PORT et PG_DATA_DIR non configuré." >&2
  echo "Démarrer votre instance PostgreSQL, ou renseigner PG_DATA_DIR / PG_BIN_DIR dans $ENV_FILE." >&2
  exit 1
fi
if [ ! -d "$PG_DATA_DIR" ]; then
  echo "PG_DATA_DIR introuvable : $PG_DATA_DIR" >&2
  exit 1
fi

require_pg_tools pg_ctl pg_isready
if [ -z "$PG_LOG_FILE" ]; then
  PG_LOG_FILE="$PG_DATA_DIR/../pg.log"
fi

echo "Démarrage PostgreSQL portable : $PG_DATA_DIR"
pg_ctl -D "$PG_DATA_DIR" -o "-p $PG_PORT" -l "$PG_LOG_FILE" start >/dev/null

for _ in $(seq 1 30); do
  if ready; then
    echo "PostgreSQL prêt ($PG_HOST:$PG_PORT)"
    exit 0
  fi
  sleep 1
done

echo "PostgreSQL non prêt après démarrage — voir $PG_LOG_FILE" >&2
exit 1
