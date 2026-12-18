# PRD MVP 01 — Keycloak ASPEN
Version 1.0 — Port 8080 — Infrastructure IAM ; périmètre démonstration.

## 1. Mission et périmètre
Fournir le login sécurisé, les identités IAM, les tokens, sessions et la déconnexion native de l'application ASPEN. Keycloak, realm aspen, reste l'autorité ; ne pas développer un serveur d'identité Java ni dupliquer les comptes/mots de passe en base applicative. Référentiel commun : 00_GUIDE_COMMUN.md.

Acteurs : utilisateur standard, administrateur IAM habilité, client web, resource servers ASPEN. L'administrateur crée les comptes de démonstration selon la procédure autorisée. Un rôle global ne donne pas de droits métier sur toutes les organisations.

## 2. MoSCoW
| ID | Priorité | Fonction et résultat attendu |
|---|---|---|
| KC-M01 | M | Démarrage Keycloak local sur 8080 avec stockage persistant ; realm aspen accessible. |
| KC-M02 | M | Client web OIDC existant ou configuré avec Authorization Code, PKCE S256, redirections/origines explicites, sans secret navigateur. |
| KC-M03 | M | Trois comptes fictifs actifs et distincts, rôles applicatifs nécessaires, authentification réussie ; MFA des comptes privilégiés inchangée. |
| KC-M04 | M | Discovery, émission d'access tokens, JWKS et audiences nécessaires à Security, Identity et Project Management ; correspondances de claims validées. |
| KC-M05 | M | Connexion via interface native Keycloak, renouvellement natif si le client le requiert, contrôle des expirations. |
| KC-M06 | M | Déconnexion de session SSO courante via OIDC natif et redirection autorisée ; nettoyage du contexte du client. |
| KC-M07 | M | Identifiants erronés, compte désactivé sur nouvelle connexion, redirections invalides et tokens invalides rejetés ; pas de secrets versionnés. |
| KC-S01 | S | Thème ASPEN et écran de connexion cohérent, seulement si le thème existant fonctionne déjà ou changement purement visuel non risqué. |
| KC-S02 | S | Libre-service mot de passe et vérification courriel si SMTP existant qualifié. |
| KC-S03 | S | Affichage des sessions dans l'Account Console native, si déjà disponible. |
| KC-C01 | C | Connexion Google via broker natif et rattachement vérifié, uniquement si les paramètres sont prêts à l'emploi et testés. |
| KC-C02 | C | Personnalisation des emails et des parcours d'inscription contrôlés. |
| KC-W01 | W | Registre offline avancé, fédération multi-IdP, SPI spécifique, moteur de risque, orchestration SLO avancée, migration IAM complète/de masse. |

Les protections déjà mises en œuvre ne sont pas dépriorisées : elles restent en vigueur. N'active pas l'offline access ni un client privilégié simplement pour le test.

## 3. Configuration cible à rapprocher de l'existant
- URL hôte : http://localhost:8080 ; realm : aspen. Issuer : http://localhost:8080/realms/aspen si discovery confirme cette valeur exacte.
- Client web existant ; identifiant candidat aspen-web. Public seulement pour un client navigateur ; le BFF existant reste confidentiel. Authorization Code, PKCE S256, pas de Direct Access Grants ni d'Implicit Flow.
- Redirect URI et post-logout redirect URI exactes : reprendre l'URL réelle du frontend et son chemin de callback. Web origins liste explicite ; pas de wildcard permissif.
- Audiences des API : reprendre les identifiants de resource servers réellement convenus (candidats aspen-security-service, aspen-identity-service, aspen-project-management-service). Attribuer par client scope/mappers de manière bornée ; éviter les audiences pour des APIs non utilisées. Ne pas confondre aud et azp.
- Clients techniques : seulement si un flux indispensable en nécessite, service account à privilèges minimaux, secrets hors dépôt ; aucun rôle admin de realm global par facilité.
- Comptes fictifs de démo : Owner de l'organisation (rôle métier dans Project Management), membre, externe. Les identifiants Keycloak stables sont ensuite liés aux identités applicatives ; pas de mot de passe par défaut dans les fichiers.
- Durées : conserver les politiques qualifiées existantes ; access token court (candidat hérité 5 min), pas de durée illimitée. Pas de changement silencieux des timeouts ou de l'assurance déjà validés.

## 4. Interfaces natives (pas d'API IAM maison)
Base realm : http://localhost:8080/realms/aspen
| Usage | Chemin relatif natif à confirmer |
|---|---|
| Discovery | GET /.well-known/openid-configuration |
| Autorisation navigateur | GET /protocol/openid-connect/auth |
| Échange code/refresh | POST /protocol/openid-connect/token |
| Clés publiques | GET /protocol/openid-connect/certs |
| Déconnexion | endpoint end_session_endpoint du discovery, typiquement /protocol/openid-connect/logout |
La bibliothèque OIDC gère state, nonce, PKCE, callbacks et renouvellement. Ne pas mettre les tokens dans les logs/URL applicatives ; utiliser les mécanismes de stockage/protection adaptés au client existant. L'Admin Console ou l'Admin API n'est accessible qu'avec les privilèges suffisants et jamais via le navigateur utilisateur ordinaire.

## 5. Règles et tests d'acceptation
| Test | Critère observable |
|---|---|
| KC-T01 (M01) | Depuis l'hôte, discovery répond 200 ; issuer égale le paramètre configuré. Après restart, realm/comptes persistent. |
| KC-T02 (M02/M03/M05) | Connexion via navigateur et callback réussi ; access token utilisable par API attendue. Mauvais mot de passe : pas de token. |
| KC-T03 (M04) | API accepte un token de bonne audience ; rejette signature altérée, issuer/audience étrangère et expiration. Tester sur les resource servers réels. |
| KC-T04 (M06) | Logout termine la session courante et empêche le renouvellement correspondant selon le flux qualifié ; retour à une redirection autorisée. Un JWT résiduel est contrôlé selon mécanisme effectivement disponible ; ne pas déclarer une révocation immédiate sans preuve. |
| KC-T05 (M07) | Redirection externe non autorisée refusée ; compte désactivé ne peut obtenir une nouvelle session. Vérifier MFA obligatoire. |
| KC-T06 (M07) | Aucun secret/mot de passe dans commit, export realm ou logs accessibles. |

## 6. Livraison / Definition of Done
Config versionnée non secrète, inventaire de la version et des clients/claims, procédure reproductible de démarrage et configuration, liste des comptes fictifs (sans passwords), résultats KC-T01..06 et traces de non-régression. Réutiliser l'existant ; si un profil manque, inscrire le gap puis modifier seulement le minimum autorisé. Références : guide commun et PRD global Keycloak/KC-09.
