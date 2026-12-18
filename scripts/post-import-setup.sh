#!/usr/bin/env bash
# Post-import realm « aspen » (Keycloak >= 26) : le format realm JSON ne peut plus
# exprimer les rôles des comptes de service (champ serviceAccountClientRoles
# supprimé). Ce script applique les affectations minimales de manière idempotente.
#
# Usage : ./scripts/post-import-setup.sh   (Keycloak doit être démarré, .env requis)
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

: "${KEYCLOAK_HOSTNAME:?KEYCLOAK_HOSTNAME manquant}"
: "${KEYCLOAK_ADMIN_USERNAME:?KEYCLOAK_ADMIN_USERNAME manquant}"
: "${KEYCLOAK_ADMIN_PASSWORD:?KEYCLOAK_ADMIN_PASSWORD manquant}"

# Schéma : client technique -> clientId -> rôles realm-management requis.
# extendre ici si un nouveau client service apparaît.
assign_roles() {
  local client_id="$1"; shift
  local roles=("$@")
  local base="http://127.0.0.1:8080"
  local token
  token="$(curl -sf -X POST "$base/realms/master/protocol/openid-connect/token" \
    -d "grant_type=password&client_id=admin-cli" \
    --data-urlencode "username=$KEYCLOAK_ADMIN_USERNAME" \
    --data-urlencode "password=$KEYCLOAK_ADMIN_PASSWORD" \
    | python -c 'import sys,json;print(json.load(sys.stdin)["access_token"])')"
  local cid rmid suid rid
  cid="$(curl -sf "$base/admin/realms/aspen/clients?clientId=$client_id" \
    -H "Authorization: Bearer $token" \
    | python -c 'import sys,json;print(json.load(sys.stdin)[0]["id"])')"
  suid="$(curl -sf "$base/admin/realms/aspen/clients/$cid/service-account-user" \
    -H "Authorization: Bearer $token" \
    | python -c 'import sys,json;print(json.load(sys.stdin)["id"])')"
  rmid="$(curl -sf "$base/admin/realms/aspen/clients?clientId=realm-management" \
    -H "Authorization: Bearer $token" \
    | python -c 'import sys,json;print(json.load(sys.stdin)[0]["id"])')"
  for r in "${roles[@]}"; do
    rid="$(curl -sf "$base/admin/realms/aspen/clients/$rmid/roles/$r" \
      -H "Authorization: Bearer $token" \
      | python -c 'import sys,json;print(json.load(sys.stdin)["id"])')"
    # NB : pas de `-o /dev/null` — MSYS_NO_PATHCONV=1 casse curl sur ce chemin.
    local resp code
    resp="$(curl -s -w $'\n%{http_code}' -X POST \
      "$base/admin/realms/aspen/users/$suid/role-mappings/clients/$rmid" \
      -H "Authorization: Bearer $token" -H "Content-Type: application/json" \
      -d "[{\"id\":\"$rid\",\"name\":\"$r\"}]")"
    code="${resp##*$'\n'}"
    [ "$code" = "204" ] || [ "$code" = "200" ] || {
      echo "  ECHEC $client_id <- realm-management/$r (HTTP $code)" >&2
      return 1
    }
    echo "  $client_id <- realm-management/$r"
  done
}

# Portée des rôles realm-management dans le rôle scope du client technique.
# Nécessaire car fullScopeAllowed=false : sans cela les rôles du compte de
# service n'entrent pas dans le token (Admin API -> 401).
assign_client_scope_roles() {
  local base="http://127.0.0.1:8080"
  local token
  token="$(curl -sf -X POST "$base/realms/master/protocol/openid-connect/token" \
    -d "grant_type=password&client_id=admin-cli" \
    --data-urlencode "username=$KEYCLOAK_ADMIN_USERNAME" \
    --data-urlencode "password=$KEYCLOAK_ADMIN_PASSWORD" \
    | python -c 'import sys,json;print(json.load(sys.stdin)["access_token"])')"
  local cid rmid
  cid="$(curl -sf "$base/admin/realms/aspen/clients?clientId=aspen-identity-admin" \
    -H "Authorization: Bearer $token" \
    | python -c 'import sys,json;print(json.load(sys.stdin)[0]["id"])')"
  rmid="$(curl -sf "$base/admin/realms/aspen/clients?clientId=realm-management" \
    -H "Authorization: Bearer $token" \
    | python -c 'import sys,json;print(json.load(sys.stdin)[0]["id"])')"
  local roles_json
  roles_json="$(for r in manage-users view-users query-users view-events; do
    curl -sf "$base/admin/realms/aspen/clients/$rmid/roles/$r" \
      -H "Authorization: Bearer $token"
    echo
  done | python -c 'import sys,json;print(json.dumps([json.loads(l) for l in sys.stdin if l.strip()]))')"
  # NB : pas de `-o /dev/null` — MSYS_NO_PATHCONV=1 casse curl sur ce chemin.
  local resp code
  resp="$(curl -s -w $'\n%{http_code}' -X POST \
    "$base/admin/realms/aspen/clients/$cid/scope-mappings/clients/$rmid" \
    -H "Authorization: Bearer $token" -H "Content-Type: application/json" \
    -d "$roles_json")"
  code="${resp##*$'\n'}"
  [ "$code" = "204" ] || [ "$code" = "200" ] || {
    echo "  ECHEC scope-mappings realm-management (HTTP $code)" >&2
    return 1
  }
  echo "  aspen-identity-admin <- scope realm-management/{manage-users,view-users,query-users,view-events}"
}

# Client scope kc-admin-api en default scope : obligatoire depuis Keycloak
# 26.8.2 (l'Admin REST exige aud=<url admin> + scope=kc-admin-api, sinon 401).
# Le realm JSON le déclare déjà pour les imports futurs ; ce garde-fou couvre
# les realms importés avant ce correctif.
ensure_kc_admin_api_scope() {
  local base="http://127.0.0.1:8080"
  local token
  token="$(curl -sf -X POST "$base/realms/master/protocol/openid-connect/token" \
    -d "grant_type=password&client_id=admin-cli" \
    --data-urlencode "username=$KEYCLOAK_ADMIN_USERNAME" \
    --data-urlencode "password=$KEYCLOAK_ADMIN_PASSWORD" \
    | python -c 'import sys,json;print(json.load(sys.stdin)["access_token"])')"
  local result
  result="$(curl -sf "$base/admin/realms/aspen/clients?clientId=aspen-identity-admin" \
    -H "Authorization: Bearer $token" \
    | python -c 'import sys,json;print(json.load(sys.stdin)[0]["id"])')"
  local cid
  cid="$result"
  # Résolution exacte du scope par nom (le filtre ?name= est approximatif).
  local sid
  sid="$(curl -sf "$base/admin/realms/aspen/client-scopes" \
    -H "Authorization: Bearer $token" \
    | python -c 'import sys,json;print(next(s["id"] for s in json.load(sys.stdin) if s["name"]=="kc-admin-api"))')"
  local already
  already="$(curl -sf "$base/admin/realms/aspen/clients/$cid/default-client-scopes" \
    -H "Authorization: Bearer $token" \
    | python -c 'import sys,json;print("yes" if any(s["name"]=="kc-admin-api" for s in json.load(sys.stdin)) else "no")')"
  if [ "$already" = "yes" ]; then
    echo "  kc-admin-api déjà présent sur aspen-identity-admin"
    return 0
  fi
  # NB : pas de `-o /dev/null` — MSYS_NO_PATHCONV=1 casse curl sur ce chemin.
  local resp code
  resp="$(curl -s -w $'\n%{http_code}' -X PUT \
    "$base/admin/realms/aspen/clients/$cid/default-client-scopes/$sid" \
    -H "Authorization: Bearer $token")"
  code="${resp##*$'\n'}"
  [ "$code" = "204" ] || [ "$code" = "200" ] || {
    echo "  ECHEC ajout kc-admin-api (HTTP $code)" >&2
    return 1
  }
  echo "  aspen-identity-admin += default-client-scope kc-admin-api"
}

# SMTP du realm (lot L4) : le realm JSON canonique ne porte pas de smtpServer
# (hôte/relais propre à chaque environnement, secrets externalisés dans .env).
# Idempotent : relit le realm, met à jour smtpServer, réinjecte la représentation.
configure_smtp() {
  local base="http://127.0.0.1:8080"
  local token realm_json
  token="$(curl -sf -X POST "$base/realms/master/protocol/openid-connect/token" \
    -d "grant_type=password&client_id=admin-cli" \
    --data-urlencode "username=$KEYCLOAK_ADMIN_USERNAME" \
    --data-urlencode "password=$KEYCLOAK_ADMIN_PASSWORD" \
    | python -c 'import sys,json;print(json.load(sys.stdin)["access_token"])')"
  # NB : fichier temporaire relatif — MSYS_NO_PATHCONV=1 casse curl sur /tmp et /dev/null.
  local realm_json=".post-import-realm-$$.json"
  curl -sf "$base/admin/realms/aspen" -H "Authorization: Bearer $token" -o "$realm_json"
  python - "$realm_json" <<'PY'
import json, sys, os
path = sys.argv[1]
with open(path, encoding="utf-8") as f:
    realm = json.load(f)
host = os.environ.get("ASPEN_SMTP_HOST", "mailpit")
port = os.environ.get("ASPEN_SMTP_PORT", "1025")
user = os.environ.get("ASPEN_SMTP_USERNAME", "")
smtp = {
    "host": host,
    "port": port,
    "from": os.environ.get("ASPEN_SMTP_FROM", "aspen@localhost"),
    "fromDisplayName": os.environ.get("ASPEN_SMTP_FROM_DISPLAY_NAME", "ASPEN"),
    "replyTo": os.environ.get("ASPEN_SMTP_REPLY_TO", ""),
    "envelopeFrom": os.environ.get("ASPEN_SMTP_ENVELOPE_FROM", ""),
    "ssl": os.environ.get("ASPEN_SMTP_SSL", "false"),
    "starttls": os.environ.get("ASPEN_SMTP_STARTTLS", "false"),
    "auth": "true" if user else "false",
}
if user:
    smtp["user"] = user
    smtp["password"] = os.environ.get("ASPEN_SMTP_PASSWORD", "")
realm["smtpServer"] = smtp
with open(path, "w", encoding="utf-8") as f:
    json.dump(realm, f)
PY
  local code
  code="$(curl -s -w $'\n%{http_code}' -X PUT "$base/admin/realms/aspen" \
    -H "Authorization: Bearer $token" -H "Content-Type: application/json" \
    --data-binary "@$realm_json" | tail -n1)"
  [ "$code" = "204" ] || {
    echo "  ECHEC configuration SMTP du realm (HTTP $code)" >&2
    rm -f "$realm_json"
    return 1
  }
  rm -f "$realm_json"
  echo "  realm smtpServer <- ${ASPEN_SMTP_HOST:-mailpit}:${ASPEN_SMTP_PORT:-1025} (from ${ASPEN_SMTP_FROM:-aspen@localhost})"
}

# Attribut utilisateur `permissions` déclaré dans le user profile : sans cette
# déclaration, Keycloak 26 filtre silencieusement l'attribut (PUT 204 mais absent)
# et le mapper `permissions-claim` d'aspen-frontend reste inerte (GAP-CONTRACT-01).
ensure_permissions_attribute() {
  # Python pur : évite les aléas curl/fichier sous MSYS (exit 23 sur -o mktemp).
  python - <<'PY'
import json, os, sys, urllib.request, urllib.parse

env = {}
for line in open(".env", encoding="utf-8"):
    if "=" in line and not line.startswith("#"):
        k, v = line.strip().split("=", 1)
        env[k] = v
base = "http://127.0.0.1:8080"
data = urllib.parse.urlencode({
    "grant_type": "password", "client_id": "admin-cli",
    "username": env["KEYCLOAK_ADMIN_USERNAME"],
    "password": env["KEYCLOAK_ADMIN_PASSWORD"],
}).encode()
token = json.load(urllib.request.urlopen(urllib.request.Request(
    base + "/realms/master/protocol/openid-connect/token", data=data)))["access_token"]
h = {"Authorization": "Bearer " + token, "Content-Type": "application/json"}
url = base + "/admin/realms/aspen/users/profile"
up = json.load(urllib.request.urlopen(urllib.request.Request(url, headers=h)))
attrs = up.setdefault("attributes", [])
if any(a.get("name") == "permissions" for a in attrs):
    print("  attribut permissions déjà déclaré")
    sys.exit(0)
attrs.append({
    "name": "permissions", "displayName": "Permissions", "multivalued": True,
    "permissions": {"view": ["admin"], "edit": ["admin"]},
})
req = urllib.request.Request(url, data=json.dumps(up).encode(), headers=h, method="PUT")
code = urllib.request.urlopen(req).status
if code != 200:
    print("  ECHEC déclaration attribut permissions (HTTP %s)" % code, file=sys.stderr)
    sys.exit(1)
print("  attribut utilisateur permissions déclaré (user profile)")
PY
}

echo "Affectations post-import realm 'aspen' :"
assign_roles aspen-identity-admin manage-users view-users query-users view-events
assign_client_scope_roles
ensure_kc_admin_api_scope
ensure_permissions_attribute
configure_smtp
