#!/usr/bin/env bash
# Healthcheck Keycloak sans curl (image minimale sans curl).
# Les endpoints /health/* sont exposés sur le management port 9000.
set -u

exec 3<>/dev/tcp/127.0.0.1/9000 || exit 1
printf 'GET /health/ready HTTP/1.1\r\nHost: localhost\r\nAccept: application/json\r\nConnection: close\r\n\r\n' >&3
response="$(cat <&3)"
exec 3<&-
exec 3>&-

printf '%s' "$response" | grep -Eq '"status"[[:space:]]*:[[:space:]]*"UP"'
