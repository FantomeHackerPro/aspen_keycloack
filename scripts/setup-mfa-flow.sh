#!/usr/bin/env bash
# Lot L6 — MFA privilégié par rôle (realm « aspen », Keycloak >= 26.8) :
#   1. rôle realm `aspen_admin` (aussi présent dans le realm JSON canonique)
#   2. flow `browser-aspen` = copie du flow `browser`, bindé sur le client
#      `aspen-frontend` via authenticationFlowBindingOverrides {"browser": <flowId>}
#   3. sous-flow « Privileged MFA » IMBRIQUÉ dans `browser-aspen forms`
#      (un sous-flow CONDITIONAL ne doit JAMAIS être au niveau racine aux
#      côtés d'exécutions ALTERNATIVE -> AuthenticationFlowException), placé
#      APRÈS Username Password Form :
#        - Condition - user role  (REQUIRED, config condUserRole=aspen_admin)
#        - OTP Form               (ALTERNATIVE)
#   4. « Browser - Conditional 2FA » (sous-flow forms hérité de la copie)
#      passé à DISABLED : sinon tout utilisateur ayant un OTP configuré est
#      challengé une 2e fois (double OTP pour les admins).
#   5. provider_id du sous-flow DOIT être `basic-flow` (un `generic` provoque
#      AuthenticationFlowException « Unknown flow provider type » au runtime).
#
# Idempotent : chaque étape vérifie l'existant avant de créer.
# NB : la clé de config du condition rôle est `condUserRole` (PAS `role`).
#
# Usage : ./scripts/setup-mfa-flow.sh   (.env requis, Keycloak démarré)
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

BASE="http://127.0.0.1:8080"
REALM="aspen"
ADMIN_ROLE="aspen_admin"
FLOW_ALIAS="browser-aspen"
SUBFLOW_ALIAS="Privileged MFA"
CLIENT_ID="aspen-frontend"

TOKEN="$(curl -sf -X POST "$BASE/realms/master/protocol/openid-connect/token" \
  -d "grant_type=password&client_id=admin-cli" \
  --data-urlencode "username=$KEYCLOAK_ADMIN_USERNAME" \
  --data-urlencode "password=$KEYCLOAK_ADMIN_PASSWORD" \
  | python -c 'import sys,json;print(json.load(sys.stdin)["access_token"])')"

auth() { curl -sf -H "Authorization: Bearer $TOKEN" "$@"; }

echo "== 1/5 rôle realm $ADMIN_ROLE"
# NB : pas de `-o /dev/null` — MSYS_NO_PATHCONV=1 casse curl sur ce chemin.
resp="$(curl -s -w $'\n%{http_code}' -X POST \
  "$BASE/admin/realms/$REALM/roles" -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d "{\"name\":\"$ADMIN_ROLE\",\"description\":\"ASPEN privileged account - MFA (OTP) required at login\"}")"
code="${resp##*$'\n'}"
[ "$code" = "201" ] || [ "$code" = "409" ] || { echo "  ECHEC role ($code)" >&2; exit 1; }
echo "  ok ($code)"

echo "== 2/5 flow $FLOW_ALIAS"
FLOW_ID="$(auth "$BASE/admin/realms/$REALM/authentication/flows" \
  | python -c 'import sys,json
flows=json.load(sys.stdin)
m=[f for f in flows if f.get("alias")=="'"$FLOW_ALIAS"'"]
print(m[0]["id"] if m else "")')"
if [ -z "$FLOW_ID" ]; then
  BROWSER_ID="$(auth "$BASE/admin/realms/$REALM/authentication/flows" \
    | python -c 'import sys,json
flows=json.load(sys.stdin)
m=[f for f in flows if f.get("alias")=="browser" and f.get("topLevel")]
print(m[0]["id"])')"
  resp="$(curl -s -w $'\n%{http_code}' -X POST \
    "$BASE/admin/realms/$REALM/authentication/flows/$BROWSER_ID/copy" \
    -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
    -d "{\"newName\":\"$FLOW_ALIAS\"}")"
  code="${resp##*$'\n'}"
  [ "$code" = "201" ] || { echo "  ECHEC copy flow ($code)" >&2; exit 1; }
  FLOW_ID="$(auth "$BASE/admin/realms/$REALM/authentication/flows" \
    | python -c 'import sys,json
flows=json.load(sys.stdin)
m=[f for f in flows if f.get("alias")=="'"$FLOW_ALIAS"'"]
print(m[0]["id"])')"
  echo "  créé ($FLOW_ID)"
else
  echo "  existant ($FLOW_ID)"
fi

echo "== 3/5 sous-flow « $SUBFLOW_ALIAS » dans forms"
# Alias du subflow forms dans le flow copié : « <FLOW_ALIAS> forms »
FORMS_ALIAS="${FLOW_ALIAS} forms"
FORMS_URL="${FORMS_ALIAS// /%20}"
SUB_EXEC="$(auth "$BASE/admin/realms/$REALM/authentication/flows/$FORMS_URL/executions" \
  | python -c 'import sys,json
for e in json.load(sys.stdin):
    if e.get("displayName")=="'"$SUBFLOW_ALIAS"'" or (e.get("authenticationFlow") and "Privileged" in (e.get("displayName") or "")):
        print(e["id"]); break')"
if [ -z "$SUB_EXEC" ]; then
  curl -sf -X POST "$BASE/admin/realms/$REALM/authentication/flows/$FORMS_URL/executions/flow" \
    -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
    -d "{\"alias\":\"$SUBFLOW_ALIAS\",\"type\":\"basic-flow\",\"provider\":\"basic-flow\",\"priority\":20}" \
    >/dev/null
  SUB_EXEC="$(auth "$BASE/admin/realms/$REALM/authentication/flows/$FORMS_URL/executions" \
    | python -c 'import sys,json
for e in json.load(sys.stdin):
    if "Privileged" in (e.get("displayName") or ""):
        print(e["id"]); break')"
  echo "  créé (exec $SUB_EXEC)"
else
  echo "  existant (exec $SUB_EXEC)"
fi
# requirement CONDITIONAL sur l'exécution du sous-flow
curl -sf -X PUT "$BASE/admin/realms/$REALM/authentication/flows/$FORMS_URL/executions" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d "{\"id\":\"$SUB_EXEC\",\"requirement\":\"CONDITIONAL\"}" >/dev/null
# position : après « Browser - Conditional 2FA » (descendre 2 crans si nécessaire)
for _ in 1 2; do
  curl -sf -X POST "$BASE/admin/realms/$REALM/authentication/executions/$SUB_EXEC/lower-priority" \
    -H "Authorization: Bearer $TOKEN" >/dev/null || true
done

echo "== 4/5 exécutions internes du sous-flow"
# Les enfants sont adressés via l'alias du sous-flow (unique dans le realm)
CHILDREN="$(auth "$BASE/admin/realms/$REALM/authentication/flows/${SUBFLOW_ALIAS// /%20}/executions")"
COND_ID="$(printf '%s' "$CHILDREN" | python -c 'import sys,json
for e in json.load(sys.stdin):
    if e.get("providerId")=="conditional-user-role": print(e["id"]); break')"
OTP_ID="$(printf '%s' "$CHILDREN" | python -c 'import sys,json
for e in json.load(sys.stdin):
    if e.get("providerId")=="auth-otp-form": print(e["id"]); break')"
if [ -z "$COND_ID" ]; then
  curl -sf -X POST "$BASE/admin/realms/$REALM/authentication/flows/${SUBFLOW_ALIAS// /%20}/executions/execution" \
    -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
    -d '{"provider":"conditional-user-role"}' >/dev/null
  CHD2="$(auth "$BASE/admin/realms/$REALM/authentication/flows/${SUBFLOW_ALIAS// /%20}/executions")"
  COND_ID="$(printf '%s' "$CHD2" | python -c 'import sys,json
for e in json.load(sys.stdin):
    if e.get("providerId")=="conditional-user-role": print(e["id"]); break')"
fi
if [ -z "$OTP_ID" ]; then
  curl -sf -X POST "$BASE/admin/realms/$REALM/authentication/flows/${SUBFLOW_ALIAS// /%20}/executions/execution" \
    -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
    -d '{"provider":"auth-otp-form"}' >/dev/null
  CHD3="$(auth "$BASE/admin/realms/$REALM/authentication/flows/${SUBFLOW_ALIAS// /%20}/executions")"
  OTP_ID="$(printf '%s' "$CHD3" | python -c 'import sys,json
for e in json.load(sys.stdin):
    if e.get("providerId")=="auth-otp-form": print(e["id"]); break')"
fi
# requirements : condition REQUIRED, OTP ALTERNATIVE (idempotent)
curl -sf -X PUT "$BASE/admin/realms/$REALM/authentication/flows/${SUBFLOW_ALIAS// /%20}/executions" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d "{\"id\":\"$COND_ID\",\"requirement\":\"REQUIRED\"}" >/dev/null
curl -sf -X PUT "$BASE/admin/realms/$REALM/authentication/flows/${SUBFLOW_ALIAS// /%20}/executions" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d "{\"id\":\"$OTP_ID\",\"requirement\":\"ALTERNATIVE\"}" >/dev/null
# config rôle — clé OBLIGATOIRE : condUserRole (pas « role »)
curl -sf -X POST "$BASE/admin/realms/$REALM/authentication/executions/$COND_ID/config" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d "{\"alias\":\"Condition - user role\",\"config\":{\"condUserRole\":\"$ADMIN_ROLE\",\"negate\":\"false\"}}" >/dev/null
echo "  ok (cond=$COND_ID otp=$OTP_ID)"

echo "== 4b/5 désactivation « Browser - Conditional 2FA » (évite le double OTP)"
# Le sous-flow 2FA standard se déclencherait pour TOUT utilisateur ayant un OTP
# configuré → un admin avec aspen_admin serait challengé deux fois. Le MFA
# privilégié ci-dessus est l'unique source d'OTP dans browser-aspen.
TFA_EXEC="$(auth "$BASE/admin/realms/$REALM/authentication/flows/$FORMS_URL/executions" \
  | python -c 'import sys,json
for e in json.load(sys.stdin):
    if e.get("level")==0 and e.get("authenticationFlow") and "Conditional 2FA" in (e.get("displayName") or ""):
        print(e["id"]); break')"
if [ -n "$TFA_EXEC" ]; then
  curl -sf -X PUT "$BASE/admin/realms/$REALM/authentication/flows/$FORMS_URL/executions" \
    -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
    -d "{\"id\":\"$TFA_EXEC\",\"requirement\":\"DISABLED\"}" >/dev/null
  echo "  ok (exec $TFA_EXEC)"
fi

echo "== 5/5 binding client $CLIENT_ID -> $FLOW_ALIAS"
CLIENT_UUID="$(auth "$BASE/admin/realms/$REALM/clients?clientId=$CLIENT_ID" \
  | python -c 'import sys,json;print(json.load(sys.stdin)[0]["id"])')"
auth "$BASE/admin/realms/$REALM/clients/$CLIENT_UUID" -o client_rep.json
python - "$FLOW_ID" <<'PY'
import json,sys
flow_id=sys.argv[1]
d=json.load(open('client_rep.json',encoding='utf-8'))
d.pop('id',None)
d['authenticationFlowBindingOverrides']={'browser':flow_id}
json.dump(d,open('client_put.json','w',encoding='utf-8'))
PY
resp="$(curl -s -w $'\n%{http_code}' -X PUT \
  "$BASE/admin/realms/$REALM/clients/$CLIENT_UUID" -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" -d @client_put.json)"
code="${resp##*$'\n'}"
rm -f client_rep.json client_put.json
[ "$code" = "204" ] || { echo "  ECHEC binding ($code)" >&2; exit 1; }
echo "  ok"

echo "== Terminé — MFA privilégié actif pour les comptes $ADMIN_ROLE"
echo "   Procédure enrollment : l'utilisateur se connecte SANS le rôle,"
echo "   configure son OTP (console account), puis un admin lui assigne $ADMIN_ROLE."
