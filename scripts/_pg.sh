#!/usr/bin/env bash
# Aides PostgreSQL LOCAL (aucune image Docker PostgreSQL).
# À sourcer après chargement du fichier d'environnement (.env).
# Les clients psql / pg_dump / pg_restore doivent être installés sur l'hôte.
#
# KEYCLOAK_DB_HOST / KEYCLOAK_DB_PORT désignent ici l'adresse de la base telle que
# vue DEPUIS L'HÔTE (par défaut localhost:5433, l'instance du projet — pas le 5432
# générique de l'hôte). Le conteneur Keycloak, lui, atteint l'hôte via
# host.docker.internal (voir docker-compose.yml).

PG_HOST="${KEYCLOAK_DB_HOST:-localhost}"
PG_PORT="${KEYCLOAK_DB_PORT:-5433}"

# Binaires PostgreSQL natifs non standard (ex. instance portable) : PG_BIN_DIR
# permet de les rendre visibles aux scripts sans modifier le PATH système.
if [ -n "${PG_BIN_DIR:-}" ]; then
  # Accepte les chemins Windows (D:/...) et Unix (/d/...) : normalise pour MSYS.
  PG_BIN_DIR="$(cygpath -u "$PG_BIN_DIR" 2>/dev/null || printf '%s' "$PG_BIN_DIR")"
  if [ -d "$PG_BIN_DIR" ]; then
    PATH="$PG_BIN_DIR:$PATH"
  fi
fi

require_pg_tools() {
  local t
  for t in "$@"; do
    command -v "$t" >/dev/null 2>&1 || {
      echo "Outil introuvable sur l'hôte : $t (installer les clients PostgreSQL locaux)" >&2
      exit 1
    }
  done
}

# psql avec le superuser d'administration (création/suppression de bases, rôles).
pg_admin() {
  PGPASSWORD="$POSTGRES_ADMIN_PASSWORD" psql -v ON_ERROR_STOP=1 \
    -h "$PG_HOST" -p "$PG_PORT" -U "$POSTGRES_ADMIN_USER" "$@"
}

# psql avec le rôle applicatif Keycloak (non-superuser).
pg_app() {
  PGPASSWORD="$KEYCLOAK_DB_PASSWORD" psql -v ON_ERROR_STOP=1 \
    -h "$PG_HOST" -p "$PG_PORT" -U "$KEYCLOAK_DB_USER" "$@"
}

# Crée (si absents) le rôle applicatif non-superuser puis la base $1 qui lui appartient.
pg_ensure_role_and_db() {
  local db="$1"
  pg_admin -d postgres \
    --set=app_user="$KEYCLOAK_DB_USER" \
    --set=app_password="$KEYCLOAK_DB_PASSWORD" \
    --set=app_db="$db" <<'SQL'
SELECT format('CREATE ROLE %I WITH LOGIN PASSWORD %L NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS', :'app_user', :'app_password')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = :'app_user')
\gexec

SELECT format('CREATE DATABASE %I OWNER %I', :'app_db', :'app_user')
WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = :'app_db')
\gexec
SQL
}
