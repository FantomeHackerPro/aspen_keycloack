# Audit « bonnes pratiques Keycloak » — ASPEN Keycloak

Périmètre : `docker-compose.yml`, `keycloak/`, `proxy/`, `.gitignore`.
Keycloak 26.8.2. **Aucun conteneur n'a été lancé** pour produire ces
modifications : valider par `docker compose --profile prod config`, un démarrage
complet puis `scripts/healthcheck.sh` et `tests/`.

## 0. Base de données : PostgreSQL local uniquement (aucune image PostgreSQL)

Décision : Keycloak utilise **la base PostgreSQL locale de l'hôte** dans tous les
cas. Plus aucune image ni aucun conteneur PostgreSQL dans le dépôt.

- `docker-compose.yml` : service `postgres`, profil `test` et volume
  `postgres_data` supprimés ; dossier `postgres/` supprimé.
- `scripts/init-db.sh` (nouveau) : crée, de façon idempotente, le rôle non-superuser
  et la base sur l'instance locale (remplace `postgres/init/01-keycloak-db.sh`).
- `scripts/backup.sh` et `restore.sh` : utilisent `pg_dump`, `psql` et `pg_restore`
  **installés sur l'hôte** (plus de client Docker `postgres:18.7-alpine3.24`).
  `restore.sh` recrée la base avec `DROP DATABASE ... WITH (FORCE)` (PostgreSQL 13+).
- `tests/` : ils travaillent sur une base `<KEYCLOAK_DB_NAME>_test` de l'instance
  locale, créée puis supprimée à chaque test ; la base réelle n'est jamais touchée.
  `test_isolation.sh` vérifie désormais l'absence de PostgreSQL dans Compose, le
  rôle non-superuser et l'accès du conteneur Keycloak à la base de l'hôte.
- `.env.example`, `README.md`, `docs/INDEX_EXIGENCES.md`, `scripts/upgrade.md` mis à jour.

Prérequis nouveaux : clients PostgreSQL (`psql`, `pg_dump`, `pg_restore`) sur
l'hôte, de version compatible avec le serveur. Écart avec le PRD §2 (qui admettait
un conteneur PostgreSQL en local) : assumé, à consigner dans le PRD.
Les tests ont besoin de `POSTGRES_ADMIN_*` pour créer la base de test.

## 1. Modifications appliquées

| Fichier | Changement | Pourquoi |
|---|---|---|
| `docker-compose.yml` (prod) | `start --optimized --import-realm` (options health/metrics retirées de la ligne de commande) | La config build-time est déjà figée par `keycloak/Dockerfile` ; évite un re-build au démarrage et tout écart entre environnements. |
| `docker-compose.yml` (prod) | `KC_LOG_CONSOLE_OUTPUT=json` | Logs structurés exigés par le PRD (NFR-OBS), exploitables par un SIEM. |
| `docker-compose.yml` | `security_opt: no-new-privileges`, `cap_drop: ALL` | Moindre privilège du conteneur. |
| `docker-compose.yml` | `mem_limit` (`KEYCLOAK_MEM_LIMIT`, 1536m) + `JAVA_OPTS_KC_HEAP` en pourcentage | Tas JVM dimensionné sur la limite du conteneur, pas d'OOM-kill surprise. |
| `aspen-realm.json` | `passwordPolicy` : 12 caractères min., maj./min./chiffre/spécial, ≠ identifiant et email, historique 5 | Politique de mots de passe explicite (aucune n'existait). |
| `aspen-realm.json` | Détection de force brute paramétrée (5 échecs, attente progressive 60 s → 15 min, pas de verrouillage définitif) | `bruteForceProtected` seul laisse les valeurs par défaut implicites. |
| `aspen-realm.json` | Durées explicites : access token 300 s, code d'autorisation 60 s, SSO idle 30 min / max 10 h ; `revokeRefreshToken=true`, `refreshTokenMaxReuse=0` | Rotation des refresh tokens et durées documentées, versionnées. |
| `aspen-realm.json` | `eventsExpiration` 900 s → 30 jours, idem événements admin ; écouteur `jboss-logging` explicite | 15 minutes est inutilisable pour l'audit. Durée de rétention **à confirmer** (RGPD). |
| `aspen-realm.json` | `aspen-api` : `publicClient=false` | Un client `bearerOnly` n'a pas à être public (configuration contradictoire). |
| `proxy/nginx-keycloak.conf.example` | Réécriture : blocage `/admin`, `/realms/master`, `/metrics`, `/health` hors IP autorisées ; limitation de débit sur token et login-actions ; HSTS ; suites TLS Mozilla ; tampons élargis ; en-têtes factorisés ; `X-Forwarded-For` en `$remote_addr` ; suppression du `if` et des en-têtes WebSocket inutiles (ils désactivaient le keepalive) | Réduction de la surface d'attaque et correction de défauts de configuration. |
| `.gitignore` | `backups/` et `.screenshots/` | Le chemin `infra/keycloak/backups/` ne correspondait pas à la racine de ce dépôt : les dumps risquaient d'être committés. |

## 2. À décider avant de modifier (non appliqué)

Ces points changent le comportement des applications ou demandent un test sur
une instance réelle.

1. **Deux clients SPA redondants** : `frontend-react` (port 5173) et
   `aspen-frontend` (port 5005). Garder un seul client par application.
2. **`aspen-frontend` : `directAccessGrantsEnabled=true`** (flux mot de passe,
   retiré d'OAuth 2.1, expose les mots de passe à l'application). Recommandé :
   `false`, avec code d'autorisation + PKCE uniquement. Décision « PRD-KC D1 » à
   réviser.
3. **`aspen-frontend` : `fullScopeAllowed=true`** : tous les rôles de
   l'utilisateur sont injectés dans le jeton. Recommandé : `false` avec des
   *scope mappings* limités aux rôles nécessaires.
4. **URI de redirection en `/*`** (`frontend-react`, `aspen-frontend`) : lister
   les chemins exacts (`/auth/callback`, …). Les URL `localhost` du realm, la
   CSP `frame-ancestors` comprise, doivent aussi être propres à chaque
   environnement (réaliser un fichier de realm par environnement ou un
   remplacement de variables à l'import).
5. **Secrets des clients confidentiels** (`aspen-identity-admin`,
   `aspen-security-service`) : aucun `secret` dans le JSON, Keycloak en génère un
   aléatoire à l'import, que personne ne connaît. Le fournir via variable
   d'environnement à l'import, ou le régénérer et le stocker dans le coffre de
   secrets. Évaluer *Signed JWT* à la place du secret partagé.
6. **Rôle par défaut** : `defaultRole = aspen_user` remplace le composite
   standard `default-roles-aspen`, donc les nouveaux utilisateurs perdent
   `offline_access`, `uma_authorization` et les rôles de la console de compte.
   Recommandé : conserver `default-roles-aspen` et y ajouter `aspen_user`
   (à tester à l'import).
7. **Claim `permissions`** (mapper d'attribut utilisateur) : depuis Keycloak 24
   les attributs non déclarés dans *User profile* ne sont pas gérés. Déclarer
   l'attribut `permissions` dans User profile, ou vérifier qu'il est bien rempli.
8. **Réinitialisation de mot de passe active sans SMTP** : `resetPasswordAllowed`
   est vrai mais aucun serveur d'envoi n'est configuré dans le realm. Configurer
   SMTP, puis envisager `verifyEmail=true`.
9. **`sslRequired`** : `external` convient en local ; passer à `all` en prod.
10. **`bearerOnly`** (`aspen-api`, `security-service`) est une option historique
    que la console actuelle ne propose plus. Préférer un client scope /
    mapper d'audience, sans client dédié aux API.
11. **Administrateur de bootstrap** : `KEYCLOAK_ADMIN_*` reste dans l'environnement.
    Après le premier démarrage, créer un administrateur nominatif avec OTP,
    supprimer le compte temporaire puis retirer ces variables.
12. **Événements admin avec représentation** (`adminEventsDetailsEnabled`) : utile
    à l'audit mais peut consigner des données sensibles ; à valider avec la
    politique de protection des données.
13. **Nom de base `keycloack_db`** (faute de frappe, cohérente partout dans le
    dépôt) : à corriger pour un déploiement neuf ; sinon sans effet fonctionnel.
14. **Base sur l'hôte** (écart assumé par rapport à KCI-009) : maintenir
    `pg_hba.conf` strict et un rôle non-superuser (déjà le cas).
