#!/usr/bin/env bash
# Vérifie que les données de la base LOCALE survivent à un redémarrage de Keycloak
# (marqueur SQL + realm `aspen` toujours servi, sans réimport).
set -euo pipefail
# shellcheck disable=SC1091
. "$(dirname "${BASH_SOURCE[0]}")/_common.sh"
trap cleanup_test_db EXIT

MARKER="persistence-$(date +%s)"
TABLE="aspen_persistence_test"
DISCOVERY="http://127.0.0.1:8080/realms/aspen/.well-known/openid-configuration"

echo "Démarrage de Keycloak sur la base locale de test $TEST_DB..."
start_keycloak_on_test_db
wait_http "$DISCOVERY"

echo "Création du marqueur $MARKER..."
psql_test -c "CREATE TABLE IF NOT EXISTS $TABLE(marker text);"
psql_test -c "INSERT INTO $TABLE(marker) VALUES ('$MARKER');"

echo "Redémarrage de Keycloak..."
"${COMPOSE[@]}" restart "$KEYCLOAK_SERVICE"
wait_container_healthy "$KEYCLOAK_CONTAINER"
wait_http "http://127.0.0.1:9000/health/ready"
wait_http "$DISCOVERY"

echo "Vérification après redémarrage..."
FOUND="$(psql_test -t -A -c "SELECT marker FROM $TABLE WHERE marker='$MARKER' LIMIT 1;")"
[ "$FOUND" = "$MARKER" ] || { echo "Marqueur absent après redémarrage" >&2; exit 1; }
echo "PASS: les données de la base locale ont survécu au redémarrage."
