#!/usr/bin/env bash
# Scan léger des secrets : fichiers versionnables + logs Compose.
set -euo pipefail
export MSYS_NO_PATHCONV=1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$BASE_DIR"
REPO_ROOT="$(git rev-parse --show-toplevel)"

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

fail=0

echo "Scan des fichiers versionnables (hors .env ignoré)..."
# git ls-files --others --exclude-standard liste les fichiers non ignorés même
# avant le premier commit. On ajoute --cached pour les fichiers déjà indexés.
mapfile -t FILES < <(git -C "$REPO_ROOT" ls-files --cached --others --exclude-standard 2>/dev/null || true)
if [ ${#FILES[@]} -eq 0 ]; then
  echo "WARN: aucun fichier listé par git; scan désactivé" >&2
else
  PATTERN='BEGIN [A-Z ]*PRIVATE KEY|AKIA[0-9A-Z]{16}|ghp_[A-Za-z0-9]{20,}|xox[baprs]-[A-Za-z0-9-]+|-----B[E]GIN'
  if (cd "$REPO_ROOT" && printf '%s\n' "${FILES[@]}" | xargs grep -nEI "$PATTERN" 2>/dev/null); then
    echo "FAIL: motif de secret détecté dans les fichiers" >&2
    fail=1
  else
    echo "OK: aucun motif de secret à haute confiance dans les fichiers"
  fi
fi

echo "Scan des logs Compose pour les valeurs secrètes du env-file..."
set -a
# shellcheck disable=SC1090
. "$ENV_FILE"
set +a
LOGS="$("${COMPOSE[@]}" logs --no-color 2>/dev/null || true)"
for var in POSTGRES_ADMIN_PASSWORD KEYCLOAK_DB_PASSWORD KEYCLOAK_ADMIN_PASSWORD BACKUP_ENCRYPTION_PASSPHRASE; do
  value="${!var:-}"
  [ -n "$value" ] || continue
  # Les valeurs factices de .env.example sont ignorées : on cherche les vraies
  # valeurs non-placeholder saisies par l'utilisateur.
  case "$value" in
    *FAKE*|*EXAMPLE*|*CHANGE_ME*|*YOUR_*|*"<"*|*xxxx*) continue ;;
  esac
  if printf '%s' "$LOGS" | grep -Fq "$value"; then
    echo "FAIL: valeur de $var trouvée dans les logs" >&2
    fail=1
  fi
done
if [ "$fail" -eq 0 ]; then
  echo "OK: aucune valeur secrète détectée dans les logs"
fi

[ "$fail" -eq 0 ] || exit 1
echo "PASS: test_no_secrets OK."
