# Prochaine action

**MODE = IMPLEMENT_MODULE — L0, L1, L2(audiences), L3, L4(SMTP) TERMINÉS** (Keycloak opérationnel ; realm canonique ; audiences prouvées ; durcissement ; SMTP mailpit prouvé par email réel — EV-L0 à EV-L4).

**L5 en cours** : introspection prouvée (EV-L5-001) ; prochaine étape = implémenter l'appel introspection dans identity-service/PM pour actions HIGH/CRITICAL (nécessite clients `aspen-*-introspect` par service + secrets dans env). **Reste L4** : parcours createUser→email→activation bloqué par security-service non démarré (permission USER_CREATE fail-closed) ; SMTP prod (`ASPEN_SMTP_*`). Arbitrages ouverts : A3 (password grant), A5 (`account_status`), comptes démo (GAP-REALM-02).

**Attention** : tout client custom appelant l'Admin REST Keycloak 26.8.2+ DOIT avoir le client scope `kc-admin-api` (sinon 401) — voir GAP-KC262-01.

**Puis L5** sessions/JWT résiduel → L6 MFA → L7 Google IdP (**réactiver `identity-brokering-api` v2** — coupé en L3) → L8 user profile/flows/thèmes → L9 événements/observabilité → L10 CI/CD + continuité.

**Arbitrages encore requis :**
- **A5** `account_status` (GAP-CLAIM-01, P1)
- **A3** password grant SPA (GAP-CLIENT-01, P1)
- Comptes démo (GAP-REALM-02, P2)
- Upgrade 26.8.2 → 26.8.3

**Points de vigilance :**
- L'instance PostgreSQL portable n'est pas un service Windows : documenter/créer un script de démarrage avant tout usage récurrent.
- `scripts/post-import-setup.sh` doit être rejoué après tout réimport complet du realm.
- Realm live patché via Admin REST (mappers + clients audience) **et** JSON canonique mis à jour — les deux sont cohérents ; tout réimport repart du JSON.
- GAP-REALM-02 (P2) : provisionnement des comptes démo à définir (E2E frontend bloqué, politique mot de passe 12+).
- Upgrade Keycloak 26.8.2 → 26.8.3 à arbitrer.
