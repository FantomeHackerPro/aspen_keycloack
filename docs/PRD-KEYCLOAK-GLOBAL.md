# ASPEN — PRD global Keycloak
Version 1.0.0-rc1 — 16 décembre 2026. **RC1 soumise à acceptation documentaire.**

# Référentiel commun de réalisation

## 1. Objet et statut
ASPEN doit fournir une gestion des identités et des accès cohérente entre applications, utilisateurs, organisations et services. Keycloak constitue l'autorité native d'authentification ; il n'est pas le gestionnaire des projets ni la source des autorisations métier. Ce PRD est une version de travail globale RC1, prête pour revue et analyse différentielle, non une autorisation de déploiement. Les identifiants historiques sont conservés sans renumérotation. Les fiches PRD-KCxx-EF et PRD-KCxx-AC sont des spécifications synthétiques nouvelles candidates : elles ne remplacent ni les ASP-KC existants ni les CAN-* de KC-09. L'architecture validée ne vaut ni validation d'un comportement natif ni acceptation de la réalisation.

## 2. Périmètre et utilisateurs
- Inclus : les 26 domaines KC-01 à KC-26, leurs configurations natives, intégrations, contrôles locaux ASPEN, orchestration, sécurité, audit, exploitation et qualification.
- Exclus : moteur de simulation, réécriture du Backend, implémentation anticipée de fonctionnalités hors MVP, création automatique de nouvelle infrastructure ou de nouveaux services, mise en production non autorisée.
- Acteurs : utilisateur standard, invité, utilisateur restreint, membre multi-organisation, Owner et administrateur d'organisation dans leur portée, administrateur technique, opérateur sécurité, approbateur indépendant, service technique, client OIDC, système de notification, exploitant et CI/CD. Un rôle organisationnel n'accorde pas de droit administratif Keycloak par défaut.
- Objectifs du produit : accès conforme à l'identité authentifiée et aux droits effectifs ; parcours de compte et de session fiables ; maîtrise des contextes privilégiés ; opérations sensibles traçables ; protection des données ; conservation des fonctionnalités déjà opérationnelles.

## 3. Autorités et intégration
| Composant | Autorité / responsabilité | Interdit |
|---|---|---|
| Keycloak | Credentials, authentification, realm, clients, émission de tokens, sessions natives et actions natives | Stockage d'états métier concurrent, modification de ses tables directement par ASPEN |
| Security Service | Politiques et évaluation contextualisée, restrictions applicatives, orchestration sécurité, audit, preuves de sécurité | Émission de JWT utilisateurs concurrente ; proxy universel de toutes les requêtes |
| Identity Service | Identité métier, comptes, profils selon propriété d'attribut, workflow de provisionnement/activation, projections | Authentification par mot de passe parallèle, déduire accès d'une projection |
| Project Management Service | Organisations, projets, ressources et relations métier, permission effective à la ressource | Gérer credentials ou realm par organisation, accéder à la DB des autres |
| Clients OIDC | Démarrage de l'authentification et gestion de leur contexte, contrôle de redirection et traitement logout | Se substituer aux validations serveur ou stocker tokens hors politique |
| Exploitation et CI | Configuration déclarative, promotion et opérations d'exploitation approuvées | Modifier la production ou données d'autorité hors processus |

Architecture cible : trois dépôts privés indépendants, Spring Boot, Java 25, Maven, PostgreSQL, REST/JSON ; Flyway pour les schémas ASPEN, Docker et GitHub Actions pour la livraison. Ces valeurs sont des orientations du projet ; les versions effectives et les profils doivent être inspectés. Une ancienne source cite Keycloak 26.8.2 (GLOB-01, ligne 5258) — version historique rapportée, pas une mesure courante. L'agent vérifie les versions des images, du runtime, des dépendances et la compatibilité des API avant configuration. Les exemples ci-dessous n'imposent pas de nouveaux endpoints ni de schémas.

## 4. Invariants non négociables
1. NATIVE_FIRST : exploiter et qualifier les fonctions natives avant extension.
2. REUSE_FIRST : examiner et préserver le code, les contrats et les mécanismes existants ; ne pas créer un composant par exigence.
3. Chaque service possède sa base logique ; ni SQL cross-service ni accès direct à la base Keycloak.
4. Authentification native distincte de l'activation métier et de l'autorisation de ressource.
5. Contrôles locaux indispensables : signature, type, issuer, audience, temporalité, droits effectifs, périmètre et restrictions. Un JWT cryptographiquement valide ne garantit pas accès.
6. Deny by default et fail closed pour contrôles critiques indéterminés. Aucune indisponibilité n'autorise une dégradation des invariants.
7. Appels interservices : identité technique vérifiée et preuve utilisateur si délégation requise (TECHNICAL_AND_USER_PROOF).
8. Aucune donnée secrète dans le code, les logs, les tests, les traces, les artefacts exportés ou les catalogues.
9. Autorités distinctes : demande, observation, confirmation, projection et résultat partiel ne sont pas interchangeables.
10. Sécurité prioritaire en cas de concurrence : une mutation tardive, un replay ou une restauration ne peut annuler une révocation confirmée.
11. Contrats, politiques et paramètres versionnés ; pas de réduction silencieuse des exigences ou tests.
12. Migrations EXPAND_CONTRACT, régression contrôlée ; nouvelle table, composant, endpoint, broker ou SPI seulement après écart démontré et validation appropriée.
13. Toute modification de sécurité doit être traçable, testée en environnement isolé et qualifiée à la version déployée.
14. Opérations critiques et mises en production soumises à approbation ; aucun secret, accès ou changement destructif sans autorisation.

## 5. Parcours fonctionnels transversaux
### P-01 Authentification standard
Préconditions : realm/client permis, compte métier admissible, transaction OIDC initiée et paramètres de contexte vérifiés. Le client initie une transaction OIDC ; Keycloak authentifie et émet les jetons natifs appropriés. Les services valident localement le jeton et le service qui possède la ressource applique la permission réelle et les restrictions. Les ressources d'une organisation non autorisée restent inaccessibles. En cas de timeout ou de service critique indisponible, aucune autorisation positive non vérifiée.

### P-02 Inscription/invitation
Identity Service valide la demande, vérifie les collisions et pilote la création technique via l'interface native. Les actions de vérification/initialisation restent natives ; le compte métier n'est actif que si tous les prérequis sont satisfaits. Une authentification fédérée ou un email vérifié ne vaut pas activation automatique. Un timeout de création reste indéterminé, puis vérifié avant retry.

### P-03 Opération sensible
Service propriétaire résout identités, ressource et périmètre ; Security évalue criticité, assurance, fraîcheur et restrictions. Si niveau insuffisant, demander Step-up Keycloak. Vérifier la preuve obtenue côté serveur et son lien au contexte avant exécution. Si preuve absente, expirée ou rejouée : refus. Une décision d'approbation indépendante peut être requise en plus du MFA.

### P-04 Déconnexion ou révocation
Déterminer explicitement la portée (local, client, SSO courant, globale, appareil ou offline selon politique). Appliquer le confinement si nécessaire ; demander la terminaison native et observer la confirmation. Propager les restrictions et vérifier JWT résiduels selon criticité. Gérer explicitement résultat partiel ou indéterminé ; réconcilier. Ne jamais annoncer une confirmation globale tant qu'une autorité requise reste non confirmée.

### P-05 Fédération et récupération
Une identité externe est liée par une référence fournisseur/sujet vérifiée. Le compte ASPEN reste propriétaire de son cycle de vie ; assurance externe n'est reconnue que si le mapping est autorisé et vérifiable. Récupération standard ou exceptionnelle gouvernée, preuve d'identité puis état de sécurité post-récupération ; aucun token externe ne devient un token d'accès métier.

### P-06 Administration / événement
Acteur administratif, scope, justification et droits sont vérifiés avant prévisualisation et exécution. Pour les opérations collectives ou critiques, séparation des devoirs et approbation selon politique. Événement émis par l'autorité compétente ; consommateur déduplique et vérifie l'ordre/version. Les opérations indéterminées restent réconciliables et les preuves sont conservées.

## 6. États et résultats – modèle logique candidat
- État du compte : dimensions techniques natives, métier et sécurité indépendantes ; interdiction d'un booléen unique qui écrase une restriction.
- Session : état natif observable, état applicatif de sécurité et fraîcheur de projection indépendants. Une session native active ne lève pas une restriction applicative.
- Opération : RECEIVED → VALIDATING → AUTHORIZED → EXECUTING → CONFIRMATION_PENDING → CONFIRMED, PARTIAL, INDETERMINATE ou FAILED. Les opérations rejetées aboutissent à DENIED. Les états sont des candidats conceptuels, à mapper sur les modèles déjà existants.
- En cas d'incertitude, conserver le contexte, la dernière preuve et les actions restantes ; retry borné, idempotent et soumis au contrôle de sécurité. Un refus terminal ne devient réussite qu'après une nouvelle demande autorisée ou confirmation d'autorité compatible.
- Décision d'autorisation : allow, deny, step-up requis, restriction, approbation requise ou indéterminé ; mapping exact à la nomenclature canonique et aux huit résultats validés de CONS-KC-09-07 à effectuer, ne pas introduire d'enum concurrente.

## 7. Modèle logique et invariants d'intégrité
| Concept candidat | Autorité logique | Attributs minimum / contrainte |
|---|---|---|
| Identité métier | Identity | id immuable, état métier, lien technique ; unicité selon périmètre canonique |
| Sujet technique | Keycloak | issuer + subject ; unique dans son espace de confiance ; pas de référence par e-mail seul |
| Profil/attribut | Propriétaire de l'attribut | code, type, valeur, version, provenance, permission, finalité ; validation avant mutation |
| Client / IdP | Keycloak + gouvernance | identifiant, type, trust, scopes, capabilities, version, statut ; secret externe |
| Session/contextes | Keycloak pour état natif, ASPEN pour sécurité/projection | identifiant contextualisé, subject/client, état, temps, version, fraîcheur, provenance ; aucune duplication autoritative |
| Restriction/revocation | Security + autorité native | cible, portée, motif, marqueur monotone, version, date, confirmation ; aucune résurrection |
| Opération durable | Service orchestrateur | opId, acteur, sujet, ressource, idempotency key & empreinte, état, preuve, version |
| Approbation / exception | Security / autorité prévue | portée, approbateur distinct, justification, début/fin, version ; aucun invariant contournable |
| Outbox / Inbox | Service producteur / consommateur | eventId, agrégat/version, type, payload minimal, état et idempotence |
| Audit / preuve | Producteur autoritatif | acteur, action, cible, résultat, instant UTC, corrélation, version, intégrité |

Le modèle est logique : inspecter les entités existantes et contraintes d'intégrité. Pas de relation JPA entre bases. Garantir transactions locales, optimisme/conditionnement par version ou verrouillage justifié pour concurrence ; la cohérence distribuée s'appuie sur autorités, opérations durables et réconciliation. Pour KC-09, consulter les 96 concepts et 40 objets de valeur candidats du dossier spécifique ; les fiches physiques et cardinalités sont à qualifier, pas déduites automatiquement.

## 8. Contrats et erreurs
Les opérations logiques candidates sont livrées en CSV. Elles n'imposent ni contrôleurs ni routes définitives. Les mécanismes OIDC natifs doivent utiliser discovery et les contrats de la version effective ; ne pas créer de façade login recevant le mot de passe si le parcours validé est hébergé nativement. Les contrats ASPEN exposent seulement les capacités non natives ou l'orchestration nécessaire. Respect des méthodes, statuts, pagination bornée, corrélation opaque, payload minimal, contrôle de portée et protection des secrets. Les codes 401 (authentification absente/invalide), 403 (autorisation insuffisante), 409 (conflit de version/idempotence), 422 (erreur sémantique si convention existante) et 503 (dépendance critique) sont des conventions à aligner sur les contrats existants. 202 signale une acceptation de demande, pas une confirmation de succès. Une erreur publique ne divulgue pas l'existence d'un compte ou un détail sensible.
 
## 9. Événements et cohérence distribuée
Le registre événementiel global propose des familles de faits et décisions. Ne pas traiter une commande ou une projection comme événement autoritatif. Enveloppe logique : eventId, eventType, schemaVersion, producer, occurredAt UTC, observedAt, aggregateType, aggregateId, aggregateVersion ou moyen de causalité qualifié, correlationId, causationId, provenance et payload minimal. Aucune donnée secrète. Publication via les mécanismes natifs ou Outbox transactionnelle réutilisée ; Inbox consommateur atomique avec effet métier ; livraison au moins une fois lorsque le transport le permet, effet idempotent, ordre contextualisé et non global. Distinguer retry transitoire, quarantaine durable et réconciliation ciblée ou complète. Un replay contrôlé ne peut lever une restriction plus récente. Pas d'exactly-once distribuée sans preuve. Pour KC-09 suivre les registres et politiques validés et conserver la lacune de catalogue CAN-EVT, pas de fabrication d'identifiants.

## 10. Paramètres et objectifs opérationnels
Les durées, seuils et paramètres sont des candidats historiques tant que la version effective, la concurrence et les tests n'ont pas établi la faisabilité. La disponibilité historique ASPEN est 99,5 % (objectif, pas résultat) et la qualification ASVS_L2_PLUS est une orientation validée ; l'applicabilité et la version du référentiel sont à expliciter. Les valeurs de fraîcheur de KC-UP-18 sont MEDIUM 30 min, HIGH 5 min, CRITICAL 2 min, avec qualification du mapping Keycloak. KC-UP-19 : lien de récupération 15 min, demande exceptionnelle 72 h et protection post-récupération critique 24 h. KC-UP-20 : MFA PRIVILEGED, facteurs MULTIPLE, déploiement PROGRESSIVE. KC-UP-21 : création BOTH, liaison VERIFIED, identités MULTIPLE, synchronisation SELECTIVE_SYNC. KC-UP-22 : HYBRID_DELETE, restauration 30 jours, inactivité NOTIFY_ONLY, transfert Owner obligatoire. Les autres paramètres sont conservés dans les registres ; ne pas inventer TTL, caches, RTO/RPO, seuils, quantité d'instances ni durées de rétention. Les durées de sessions candidates de KC-09 sont détaillées dans son registre 18.
 
## 11. Baseline et méthode différentielle
Inspecter dans chaque dépôt : commit et worktree, pom, paramètres expurgés, Docker, ressources/keycloak, clients, migrations déjà appliquées, services, controllers, authorization guards, modèles, contracts, tests, workflows, dépendances. Ne pas modifier le code pendant l'inventaire ; identifier et exclure les secrets. Mesurer les comportements natifs Keycloak sur une version épinglée, en environnement isolé et avec données synthétiques. Pour chaque exigence, classifier NOT_ASSESSED, EXISTING_QUALIFIED, EXISTING_UNQUALIFIED, EXISTING_PARTIAL, EXISTING_NON_COMPLIANT, NATIVE_CONFIGURABLE, EXTENDABLE, MISSING, INDETERMINATE ou NOT_APPLICABLE sur preuves. Une absence de preuve ne signifie pas MISSING. Les observations historiques de GLOB-01 ne sont pas un audit des branches courantes.

## 12. Réalisation par incréments verticaux
Les lots sont des regroupements de travail candidats, pas des tickets. L'ordre est dépendant de l'audit et des prérequis réels. Avant tout travail, déterminer si la capacité est native, configurable, existante conforme, à qualifier, à étendre, à corriger, ou réellement manquante. Les mécanismes transversaux (résolution de politiques, contexte sécurité, opérations idempotentes, Outbox/Inbox, audit, réconciliation) sont réutilisés ; le dossier KC-09 comporte MUT-SES-01..20. Commencer par un socle qualifié : inventaire, isolation environnements, realm/clients, OIDC et validation locale. Puis livrer identités/activation, sécurité des sessions et tokens, MFA/fédération/récupération, administration/synchronisation ; finaliser continuité/qualification. Produire des incréments testables sans fixer arbitrairement dates, sprints ou quantités de développements. Pour KC-09, préserver LOT-KC09-01..24 et INC-KC09-01..08, avec dépendances réelles à qualifier.

## 13. Qualité, acceptation et Definition of Done
Definition of Ready : source, priorité et état architectural identifiés ; conflit bloquant résolu ; baseline et impact évalués ; stratégie de réutilisation déterminée ; prérequis, contrat, données, permissions et scénario négatif définis ; changement réversible ou plan de migration approuvé. La décision d'implémenter doit indiquer les références et preuves. Definition of Done : revue diff, compilation, tests ciblés/contrats/négatifs et non-régression exécutés ; seuils qualifiés et gates respectés ; preuve avec commit, versions, environnement et résultat ; documentation et trace bidirectionnelle actualisées ; limitations et acceptation distinctes. Si runtime indisponible : NOT_EXECUTED et cause ; aucune déclaration de qualification. Tests offensifs uniquement autorisés, ciblés sur environnement de test. GITHUB_ACTIONS_BLOCKING, couverture et mutation selon seuils documentés — pas d'abaissement pour faciliter le passage. Priorité P0 pour invariant critique et écart sécurité ; P1 pour fondations ; P2/P3 pour compléments, à confirmer après audit.

## 14. Traçabilité exploitée par l'agent IA
Identifiant source / locator → décision ou statut candidat → exigence/règle → capacité → écart confirmé → lot → chemin du code + commit → test réellement exécuté → preuve → critère et acceptation. Conserver les ID historiques, les références RC1 nouvelles séparément et les statuts indépendants DOCUMENTED, ARCHITECTURE_VALIDATED, IMPLEMENTED, TESTED, QUALIFIED et ACCEPTED. Le fichier index/module-index.json dirige vers les fiches, CSV et sources. Le code est jamais modifié sur une hypothèse non arbitrée. Dans un workspace à trois dépôts, conserver l'index partagé sans dupliquer les instructions contradictoires. Lire AGENTS.md et progress/CURRENT_STATE.md avant toute nouvelle session, actualiser indice et progression après chaque lot.
 
## 15. Références techniques externes
Les liens techniques sont des sources de qualification, non une affirmation de compatibilité du runtime ASPEN. Documentation officielle Keycloak : https://www.keycloak.org/docs/latest/server_admin/ ; guide production https://www.keycloak.org/server/configuration-production ; métriques https://www.keycloak.org/server/configuration-metrics ; sécurisation OIDC https://www.keycloak.org/securing-apps/oidc-layers . La version réellement utilisée doit être confirmée puis la documentation de version correspondante consultée. Le guide d'administration précise notamment que l'arrêt de sessions n'invalide pas nécessairement les access tokens déjà délivrés ; c'est la raison d'une qualification résiduelle en KC-09/KC-10 (voir documentation gestion des sessions).


# Catalogue détaillé des modules

- [KC-01 — Infrastructure et déploiement](modules/KC-01.md) — ARBITRAGES_VALIDES_QUALIFICATION_PENDING

- [KC-02 — Configuration et gouvernance du realm](modules/KC-02.md) — ARBITRAGES_VALIDES_QUALIFICATION_PENDING

- [KC-03 — Clients OAuth2/OIDC](modules/KC-03.md) — ARBITRAGES_VALIDES_QUALIFICATION_PENDING

- [KC-04 — Client Policies et Client Profiles](modules/KC-04.md) — ARBITRAGES_VALIDES_QUALIFICATION_PENDING

- [KC-05 — Authentication Flows](modules/KC-05.md) — ARBITRAGES_VALIDES_QUALIFICATION_PENDING

- [KC-06 — User Profile et attributs utilisateurs](modules/KC-06.md) — PARTIEL_CONFIRME_PRF01_A_05

- [KC-07 — Inscription et activation des comptes](modules/KC-07.md) — SPECIFICATION_CANDIDATE_HERITAGE_A_CONSOLIDER

- [KC-08 — Mots de passe et credentials](modules/KC-08.md) — SPECIFICATION_CANDIDATE_HERITAGE_A_CONSOLIDER

- [KC-09 — Sessions, SSO et révocation](modules/KC-09.md) — ARBITRAGES_VALIDES_QUALIFICATION_PENDING

- [KC-10 — Jetons, scopes et Protocol Mappers](modules/KC-10.md) — SPECIFICATION_CANDIDATE_HERITAGE_A_CONSOLIDER

- [KC-11 — Authentification interservices](modules/KC-11.md) — SPECIFICATION_CANDIDATE_HERITAGE_A_CONSOLIDER

- [KC-12 — Réauthentification et Step-up](modules/KC-12.md) — SPECIFICATION_CANDIDATE_HERITAGE_A_CONSOLIDER

- [KC-13 — Authentification multifacteur](modules/KC-13.md) — SPECIFICATION_CANDIDATE_HERITAGE_A_CONSOLIDER

- [KC-14 — Récupération des comptes](modules/KC-14.md) — SPECIFICATION_CANDIDATE_HERITAGE_A_CONSOLIDER

- [KC-15 — Identity Brokering et Google](modules/KC-15.md) — SPECIFICATION_CANDIDATE_HERITAGE_A_CONSOLIDER

- [KC-16 — Rôles, groupes et permissions techniques](modules/KC-16.md) — SPECIFICATION_CANDIDATE_HERITAGE_A_CONSOLIDER

- [KC-17 — Administration et délégation](modules/KC-17.md) — SPECIFICATION_CANDIDATE_HERITAGE_A_CONSOLIDER

- [KC-18 — Événements et extensions SPI](modules/KC-18.md) — SPECIFICATION_CANDIDATE_HERITAGE_A_CONSOLIDER

- [KC-19 — Thèmes et interfaces d'authentification](modules/KC-19.md) — SPECIFICATION_CANDIDATE_HERITAGE_A_CONSOLIDER

- [KC-20 — SMTP et notifications](modules/KC-20.md) — SPECIFICATION_CANDIDATE_HERITAGE_A_CONSOLIDER

- [KC-21 — Cryptographie et rotation des clés](modules/KC-21.md) — SPECIFICATION_CANDIDATE_HERITAGE_A_CONSOLIDER

- [KC-22 — Durcissement de la sécurité](modules/KC-22.md) — SPECIFICATION_CANDIDATE_HERITAGE_A_CONSOLIDER

- [KC-23 — Configuration as Code et CI/CD](modules/KC-23.md) — SPECIFICATION_CANDIDATE_HERITAGE_A_CONSOLIDER

- [KC-24 — Audit, supervision et observabilité](modules/KC-24.md) — SPECIFICATION_CANDIDATE_HERITAGE_A_CONSOLIDER

- [KC-25 — Sauvegarde, restauration et continuité](modules/KC-25.md) — SPECIFICATION_CANDIDATE_HERITAGE_A_CONSOLIDER

- [KC-26 — Tests et conformité](modules/KC-26.md) — SPECIFICATION_CANDIDATE_HERITAGE_A_CONSOLIDER

Voir les catalogues historiques et candidats dans referentiels/, index/, qualification/, et les annexes KC09-L01/.
