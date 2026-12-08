#!/bin/sh
# Création de la base et du rôle applicatif Keycloak.
# Ce script s'exécute uniquement à l'initialisation d'un volume PostgreSQL vide.
# Il utilise le superuser de bootstrap pour créer un rôle non-superuser dédié.
set -eu

: "${POSTGRES_USER:?POSTGRES_USER est requis}"
: "${POSTGRES_PASSWORD:?POSTGRES_PASSWORD est requis}"
: "${KEYCLOAK_DB_NAME:?KEYCLOAK_DB_NAME est requis}"
: "${KEYCLOAK_DB_USER:?KEYCLOAK_DB_USER est requis}"
: "${KEYCLOAK_DB_PASSWORD:?KEYCLOAK_DB_PASSWORD est requis}"

# Les identifiants sont passés à psql via --set pour éviter toute interpolation
# shell dans le SQL. Les valeurs sont ensuite citées par format()/:'var'.
psql -v ON_ERROR_STOP=1 \
  --username "$POSTGRES_USER" \
  --dbname postgres \
  --set=app_user="$KEYCLOAK_DB_USER" \
  --set=app_password="$KEYCLOAK_DB_PASSWORD" \
  --set=app_db="$KEYCLOAK_DB_NAME" <<'SQL'
SELECT format('CREATE ROLE %I WITH LOGIN PASSWORD %L NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS', :'app_user', :'app_password')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = :'app_user')
\gexec

SELECT format('CREATE DATABASE %I OWNER %I', :'app_db', :'app_user')
WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = :'app_db')
\gexec

SELECT format('GRANT ALL PRIVILEGES ON DATABASE %I TO %I', :'app_db', :'app_user')
\gexec
SQL
