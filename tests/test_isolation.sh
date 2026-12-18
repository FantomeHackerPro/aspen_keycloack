#!/usr/bin/env bash
# Vérifie que Keycloak utilise bien la base LOCALE (aucune image PostgreSQL) et
# que son rôle applicatif est limité (moindre privilège, pas de base ASPEN).
set -euo pipefail
# shellcheck disable=SC1091
. "$(dirname "${BASH_SOURCE[0]}")/_common.sh"

echo "Vérification : aucun service ni image PostgreSQL dans la pile Compose..."
CONFIG="$("${COMPOSE[@]}" config 2>/dev/null)"
if printf '%s\n' "$CONFIG" | grep -Eiq '^[[:space:]]+image:[[:space:]]*(docker\.io/library/)?postgres|^  postgres:'; then
  echo "FAIL: un service ou une image PostgreSQL est défini dans Compose" >&2
  exit 1
fi
echo "OK: pas de conteneur PostgreSQL dans la pile"

echo "Vérification : le rôle applicatif n'est pas superuser..."
SUPER="$(pg_admin -d postgres -t -A -c "SELECT rolsuper OR rolcreaterole OR rolcreatedb FROM pg_roles WHERE rolname='$KEYCLOAK_DB_USER';")"
[ "$SUPER" = "f" ] || { echo "FAIL: $KEYCLOAK_DB_USER a des privilèges élevés (ou n'existe pas)" >&2; exit 1; }
echo "OK: $KEYCLOAK_DB_USER est non-superuser"

echo "Vérification : le rôle ne possède aucune autre base (identity_db, security_db, project_db...)..."
OTHERS="$(pg_admin -d postgres -t -A -c "SELECT string_agg(datname, ',') FROM pg_database WHERE datdba=(SELECT oid FROM pg_roles WHERE rolname='$KEYCLOAK_DB_USER') AND datname NOT IN ('$KEYCLOAK_DB_NAME','$TEST_DB');")"
[ -z "$OTHERS" ] || { echo "FAIL: $KEYCLOAK_DB_USER possède d'autres bases: $OTHERS" >&2; exit 1; }
echo "OK: seule la base Keycloak lui appartient"

echo "Vérification : Keycloak atteint la base locale de l'hôte depuis son conteneur..."
"${COMPOSE[@]}" up -d "$KEYCLOAK_SERVICE"
wait_container_healthy "$KEYCLOAK_CONTAINER"
docker exec "$KEYCLOAK_CONTAINER" bash -c "exec 3<>/dev/tcp/host.docker.internal/${PG_PORT}" \
  && echo "OK: keycloak -> host.docker.internal:${PG_PORT}" \
  || { echo "FAIL: le conteneur Keycloak ne joint pas la base de l'hôte" >&2; exit 1; }

echo "PASS: isolation et utilisation de la base locale validées."
