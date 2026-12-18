# ASPEN — KC-09 Gestion des sessions
## PRD architectural consolidé : mise à jour de la reconstitution documentaire
**Révision :** 0.4.0-draft  
**Date :** 16 décembre 2026  
**Jalon :** PROD-PRD-01.4 — Récupération de la fin de CONS-12 et préparation de la première livraison (jalon de travail)  
**Architecture approuvée :** TRACEABLE_HYBRID_NORMATIVE_NATIVE_FIRST_REUSE_FIRST_DIFFERENTIAL_INCREMENTAL_PRD  
**Statut validé :** PRD_ARCHITECTURE_VALIDATED_WITH_HISTORICAL_RECONSTRUCTION_NORMATIVE_SPECIFICATION_ACTUAL_DIFFERENTIAL_ASSESSMENT_DOCUMENT_PRODUCTION_AND_TECHNICAL_QUALIFICATION_PENDING

Ce dossier cumulatif actualise les constats de disponibilité des versions de travail 0.1.0 à 0.3.0. Le premier dossier historique est préservé ; le document directeur précédent et son manifeste sont conservés à titre historique. Les dossiers complets 0.2.0 et 0.3.0 restent disponibles séparément. Il ne remplace aucune décision architecturale validée. La livraison architecturale publiée, le PRD normatif exhaustif et le PRD différentiel de réalisation ne sont pas déclarés achevés.

### 1. Sources de référence

| Source | Document | Couverture |
|---|---|---|
| SRC-01 | Approfondir la gestion de projet.pdf | G1, 10 décisions historiques, 325 règles et 170 scénarios |
| SRC-02 | Messages utilisateur de cette conversation | Validations de KC-SES-12..20, CONS-01..12 et production progressive, notamment les deux confirmations tronquées dans les exports |
| SRC-03 | Rappels contextuels de travail | Source secondaire antérieure, corroboration générale de KC-SES-05 |
| SRC-04 | Texte collé(4).txt, 3 014 lignes | KC-SES-01..04 et approfondissement 05 |
| SRC-05 | Texte collé (2).txt, 21 166 lignes | KC-SES-10 (rattaché), 06..09, 11..20 ; confirmation 20 tronquée |
| SRC-06 | Texte collé (3).txt, 20 809 lignes | CONS-01..11 et CONS-12 jusqu'au §49, avec contenu de certains catalogues interactifs partiellement exporté |
| SRC-07 | Recherche historique ciblée et transcription attribuée à l’utilisateur, 16/12/2026 à 08:31:47 UTC | Validation KC-SES-05 textuellement rapportée et corroborée ; export original non joint |
| SRC-08 | Texte collé(5).txt, 10 939 lignes | CONS-07..12, fin de CONS-12 (§50–69), validations directes et stratégie de production ; widgets encore partiels |

Les quatre exports d'approfondissement sont conservés à l'identique et référencés par lignes physiques (comptage des retours à la ligne, depuis 1) et empreinte SHA-256. Les bornes d'indexation peuvent inclure des éléments de cadrage du prochain domaine. L'original utilisateur prime sur toute synthèse.

### 2. Couverture des validations de KC-09

Tous les 20 domaines disposent désormais d'un contenu d'approfondissement documentaire. 19 confirmations détaillées sont directement disponibles (18 dans les exports complets de leurs messages respectifs et celle de KC-SES-20 intégralement dans la conversation actuelle). Le texte exact rapporté de la confirmation de KC-SES-05 a été retrouvé par recherche historique (SRC-07, 16 décembre 2026 à 09:31:47 heure de Paris) et corroboré par le statut « Validé » dans SRC-05, l.10132. Les 20 décisions sont ainsi documentées : 19 preuves directes et une citation textuelle attribuée à l’utilisateur. Cette dernière ne remplace pas l’export original, toujours non joint.

| Domaine | Intitulé d'après l'approfondissement | Source | Confirmation |
|---|---|---|---|
| 01 | Architecture générale des sessions | SRC-04 | l.403 |
| 02 | Catalogue et classification des sessions | SRC-04 | l.983 |
| 03 | Cycle de vie des sessions | SRC-04 | l.1609 |
| 04 | Single Sign-On (SSO) | SRC-04 | l.2300 |
| 05 | Durées et expiration | SRC-04, SRC-05, SRC-07 | Citation textuelle retrouvée, corroborée ; original non joint |
| 06 | Persistance des sessions | SRC-05 | l.1124 |
| 07 | Renouvellement des sessions | SRC-05 | l.2031 |
| 08 | Remember Me | SRC-05 | l.3076 |
| 09 | Sessions offline | SRC-05 | l.4287 et complément l.4688 |
| 10 | Sessions simultanées et multi-appareils | SRC-05 | l.446 + rattachement explicite l.570 |
| 11 | Consultation et gestion utilisateur | SRC-05 | l.5667 |
| 12 | Déconnexion et Single Logout | SRC-05 | l.6993 |
| 13 | Révocation des sessions | SRC-05 | l.8469 |
| 14 | Restrictions et révocation des JWT | SRC-05 | l.10055 |
| 15 | Sessions suspectes et compromises | SRC-05 | l.11698 |
| 16 | Sessions fédérées | SRC-05 | l.13363 |
| 17 | Administration des sessions | SRC-05 | l.15309 |
| 18 | Synchronisation et réconciliation | SRC-05 | l.17106 |
| 19 | Gouvernance, audit et résilience | SRC-05 | l.19118 |
| 20 | Qualification, tests et conformité | SRC-05 + SRC-02 | l.21166 tronquée ; SRC-02 intégral |

La preuve de validation de KC-SES-09 et celle de KC-SES-11 manquaient dans la version 0.1.0 : elles sont désormais retrouvées directement. Pour KC-SES-10, l'approbation initialement numérotée KC-SES-06 a été explicitement réaffectée à 10 par l'utilisateur. Cela ne modifie pas le contenu. Les alias HIST-G1 et HIST-G2 du dossier 0.1.0 restent applicables aux collisions entre les deux générations. Les anciens titres et numéros sont préservés.

Les douze confirmations CONS sont disponibles directement dans les exports. SRC-08 reproduit à l'identique les cinq validations CONS-07..11 déjà disponibles dans SRC-06 ; la validation CONS-12 est maintenant retrouvée dans l'export SRC-08 l.10653, corroborant SRC-02. SRC-08 contient également les sections §50 à §69 qui manquaient dans SRC-06, et la validation de la stratégie de production hybride à l.10880. Certains widgets restent repliés : retrouver la fin du texte ne constitue pas une reconstitution exhaustive de toutes les fiches.

### 3. Paramètres temporels de KC-SES-05

Les six entrées CAN-PAR-033..038 étaient classées R (« valeur historique exacte à récupérer ») dans le dictionnaire canonique (SRC-06, l.3331–3338). L'approfondissement SRC-04 a été obtenu ; les **propositions de valeurs historiques** sont désormais localisées.

| Contexte | Idle candidat | Max candidat |
|---|---:|---:|
| Baseline SSO | 30 min | 10 h |
| Client web standard | 30 min | 10 h |
| Client privilégié | 15 min | 4 h |
| Administration technique | 10 min | 2 h |
| Activation ou récupération | 10 min | 30 min |

Autres propositions : access token utilisateur 5 min (référence héritée), machine 5 min (candidat), ID token 5 min, Authorization Code 60 s, Login Timeout 10 min, Action Timeout 5 min, Clock Skew 30 s. Fraîcheur MEDIUM/HIGH/CRITICAL 30/5/2 min. L'inactivité applicative standard est proposée avec avertissement à 25 min et protection à 30 min, privilégiée 12/15 min, administrative technique 8/10 min. Sources : SRC-04 l.2424–2496, 2508–2513, 2528–2537, 2593–2599 et 2983–3000.

Ces propositions ne sont **pas injectées silencieusement** dans CAN-PAR-033..038. Le registre 18 établit le rapprochement de travail avec SRC-04 et SRC-07, tout en préservant les entrées R originales. Les valeurs sont des candidats approuvés architecturalement selon la citation rapportée, pas des valeurs de configuration observées. La validation de la correspondance canonique par profil, la configuration native effective et son comportement restent à qualifier.

### 4. Gouvernance et correspondances désormais sourcées

Les douze macro-domaines, 48 capacités, vingt mécanismes mutualisés, matrice des vingt domaines, 40 COR-SES, six DIV-HIST et 32 invariants sont extraits des tables originales de SRC-06. Les identifiants sont conservés.

| Domaine canonique | Intitulé source |
|---|---|
| CAP-01 | Fondations et modèle des sessions |
| CAP-02 | Gouvernance des politiques |
| CAP-03 | Authentification, SSO et fédération |
| CAP-04 | Cycle de vie et persistance |
| CAP-05 | Contextes, appareils et autorisations offline |
| CAP-06 | Consultation et libre-service |
| CAP-07 | Restrictions, déconnexion et révocation |
| CAP-08 | Risques, compromissions et récupération |
| CAP-09 | Administration sécurisée |
| CAP-10 | Synchronisation et réconciliation |
| CAP-11 | Audit, observabilité et résilience |
| CAP-12 | Qualification, conformité et livraison |

La matrice source (SRC-06 l.269–288) établit Remember Me principal CAP-05, compléments CAP-03 et CAP-04. La confirmation ultérieure CONS-10 précise le rattachement principal CAP-05 et transversal CAP-04 sans renumérotation. Cette clarification est conservée ; CAP-03 reste une contribution de contexte mentionnée dans la matrice initiale. Le registre 09 reprend la matrice initiale exacte, pas une reformulation arbitraire.

### 5. Divergences historiques officielles

| Référence | Orientation ancienne | Orientation approfondie |
|---|---|---|
| DIV-HIST-01 | Remember Me désactivé | Activation explicite et conditionnelle selon le risque |
| DIV-HIST-02 | Sessions offline interdites | Autorisations offline explicitement approuvées, refus par défaut |
| DIV-HIST-03 | Durées de vie uniformes | Gouvernance native et contextuelle restrictive |
| DIV-HIST-04 | Synchronisation périodique de 60 min | Événements, polling adaptatif et réconciliation ciblée |
| DIV-HIST-05 | Réconciliation initiale 60 min / 24 h | Réconciliation ciblée 5 min et complète 60 min |
| DIV-HIST-06 | Orientation initiale d'orchestration Identity | Orchestration de sécurité canonique sous responsabilité Security Service |

Source : SRC-06 l.1957–1962. Les six thèmes identifiés en version précédente sont désormais rapprochés des identifiants officiels. Les observations supplémentaires de v0.1.0 restent des observations documentaires. Les 40 correctifs sont repris dans le registre 11, avec leur code exact et leur source. La vérification technique et la traçabilité vers chaque objet historique restent à réaliser.

### 6. État de récupération des entrées canoniques

| Catalogue | Annoncé | Entrées de base extraites | Restant |
|---|---:|---:|---:|
| CAN-POL | 80 | 80 | 0 |
| CAN-PAR | 160 | 160 | 0 |
| CAN-EF | 192 | 192 | 0 |
| CAN-RG | 288 | 288 | 0 |
| CAN-DAT | 96 | 96 | 0 |
| CAN-PERM | 144 | 0 | 144 |
| CAN-API | 128 | 0 | 128 |
| CAN-EVT | 192 | 0 | 192 |
| CAN-TST | 384 | 32 | 352 |
| CAN-AC | 192 | 16 | 176 |
| **Total** | **1 856** | **864** | **992** |

864/1 856 = 46,55 % au niveau de la récupération des entrées de base, non au niveau de la spécification normative. Le catalogue des 160 paramètres inclut les valeurs R non résolues ; les entrées de 288 règles et 96 concepts dont les identifiants sont abrégés dans les tableaux sont restituées selon les conventions explicitement annoncées. Les 32 scénarios et 16 critères extraits sont ceux de CAP-01. Les autres familles ne sont pas récupérées individuellement dans cet export : des widgets repliés ou sélecteurs n'ont fourni que leurs titres, plages ou nombres. CAN-EVT-KC09-0106 apparaît dans un exemple de fiche à l.14003–14014, où il est nommé SessionRestrictionApplied ; cet exemple traçable est enregistré séparément, sans le compter comme entrée extraite du catalogue. Ce mode de comptage, conservateur, exclut les mentions d'identifiants sans contenu individualisé.

La quantité initiale validée demeure 1 856 et les catalogues sont extensibles. Aucune entrée manquante n'est inventée. Les 864 entrées de base ne sont pas des fiches normatives complètes ; elles ne sont ni développements, ni tests exécutés, ni tables, ni endpoints imposés. Les correspondances unitaires des sources historiques, les règles de spécialisation, les versions, les preuves et les statuts différentiels restent à enrichir. Les extraits sont conservés avec leurs valeurs originales.

### 7. Organisation incrémentale retrouvée

24 titres de lots et 8 objectifs d'incréments sont désormais sourcés. La première vue globale identifie :
1. Fondations qualifiées.
2. Sessions online sécurisées.
3. Continuité et contextes de session.
4. Gestion et révocation des sessions.
5. Contextes avancés.
6. Protection adaptative.
7. Administration sécurisée.
8. Consolidation opérationnelle.

Source : SRC-06 l.18764–18787. Les douze jalons sont repris au registre 16. Les fiches détaillées des lots sont dans SRC-06 §8, et la matrice candidate des dépendances est dans §19. La trajectoire reste candidate et non planifiée, aucun ticket Jira, projet ProjectLibre ou sprint n'est créé. Les fondations de sécurité nécessaires doivent être qualifiées avant activation. La réalisation doit préserver l'existant et s'appuyer sur les preuves de l'inventaire réel.

### 8. Frontières d'autorité et maintien de l'architecture

Keycloak demeure l'autorité native des sessions et l'émetteur des jetons ASPEN. Security Service gouverne sécurité, restrictions et orchestration des opérations de sécurité ; les effets natifs restent confirmés par Keycloak. Identity Service gère l'identité canonique, le cycle de vie du compte, les projections de sessions et le libre-service. Project Management Service décide dans son périmètre métier et applique les contrôles locaux. Les clients OIDC gèrent leur contexte ; les fournisseurs externes conservent leur autorité indépendante.

La cible reste native-first, reuse-first, différentielle, sans autorité SSO parallèle, sans nouvelle infrastructure imposée et sans inspection de code prétendument réalisée. Les anciennes règles, tests et décisions restent conservés ; l'alignement complet des objets canoniques et historiques n'est pas terminé.

### 9. Conditions de passage et lacunes

| Contrôle | Constat documentaire |
|---|---|
| 10 décisions G1 et leurs références | Recensées en v0.1.0 |
| 20 approfondissements G2 | Retrouvés, avec des sections interactives incomplètes |
| 20 confirmations détaillées | 20 documentées : 19 directes, 05 textuellement rapportée et corroborée (original non joint) |
| 12 confirmations CONS | 12 directement disponibles dans les exports ; fin de CONS-12 retrouvée, widgets partiels |
| 12 CAP / 48 capacités / 20 MUT | Tables extraites |
| 40 COR-SES et 6 DIV-HIST | Tables extraites |
| 32 invariants candidats | Table extraite |
| 1 856 entrées individualisées | 864 extraites ; 992 manquantes |
| 24 lots / 8 incréments / 12 jalons | Index documentés, pas de calendrier |
| 32 diagrammes, 40 livrables logiques, 40 critères de clôture | 32 intitulés de diagrammes, 40 intitulés de livrables et 4/40 critères individualisés retrouvés ; production effective à réaliser |
| Classifications canoniques groupées | 864 entrées classées selon leur groupe source |
| Correspondances sources | 90 couples CAP–politique et 12 plages principales RG–EF ; 4 rapprochements de code candidats |
| Référentiels auxiliaires | 278 entrées auxiliaires antérieures + 194 références PRD nouvellement structurées ; 24 critères DoR ordonnés et 8 familles de Quality Gates (40 annoncés) |
| Fiches normatives et mapping unitaire exhaustif | À poursuivre |
| Inventaire de l'existant et qualification effective | Non réalisés dans ce dossier |

**Statut de travail proposé** : HISTORICAL_RECONSTRUCTION_ADVANCED_WITH_PARTIAL_CANONICAL_EXPORT_AND_NORMATIVE_MAPPING_PENDING. La clôture architecturale approuvée demeure inchangée. PROD-PRD-01 ne doit pas être clôturé tant que les lacunes documentaires bloquantes ne sont pas couvertes ou formellement gérées.

Prochaine récupération ciblée : familles dépliées des 144 permissions, 128 opérations, 192 événements ; listes CAP-02 à CAP-12 des scénarios et critères ; détails unitaires des Quality Gates et autres widgets masqués. L’export original KC-SES-05 est souhaitable pour compléter la chaîne de preuve, mais la citation textuelle retrouvée permet le rapprochement documentaire sans nouvelle validation de principe. Les autres éléments masqués des widgets seront examinés lors de l'enrichissement. Si la récupération est coûteuse ou impossible, distinguer strictement les données historiques des nouvelles formulations proposées à validation sans prétendre à une reconstruction à l'identique.

### 10. Utilisation du dossier

Le dossier 0.4.0 est un complément cumulatif aux versions de travail précédentes. Les registres au format CSV (UTF-8 BOM, points-virgules) sont destinés à la consultation, au rapprochement et à l'enrichissement. Les champs « source » et « ligne » permettent de vérifier chaque extraction dans les quatre fichiers d'origine. Le texte initial des confirmations est conservé, y compris les coupures signalées. Les anciens registres 0.1.0 sont explicitement historiques : utiliser les registres 00–34 pour les constats actuels. Aucune qualification d'exécution ou modification de configuration, base ou code n'est incluse.

### 11. Rapprochement documentaire et référentiels auxiliaires — révision 0.3.0

Le travail de la révision 0.3.0 distingue le classement original du rapprochement sémantique. Les registres 20 à 26 prolongent les sources, sans modifier les identifiants validés.

| Registre | Contenu extrait ou rapproché | Portée |
|---|---|---|
| 20 | 864 classifications par rubrique source | Chaque entrée conserve son groupe, sa famille ou sa catégorie d'origine. Le classement du Remember Me dans les groupes historiques reste visible ; le rattachement principal CAP-05 et transversal CAP-04 s'applique sans renumérotation. |
| 21 | 90 couples CAP–CAN-POL | Politiques principales expressément citées dans SRC-06, pas une association unitaire entre chaque exigence et chaque politique. |
| 22 | 12 correspondances groupe RG–plage EF | Plages principales citées pour les groupes de règles ; ne démontre pas une relation individuelle RG–EF. |
| 23 | 4 rapprochements exacts de code | Identité textuelle du code entre une politique historique et une politique canonique ; équivalence normative et sémantique à vérifier. |
| 24 | 278 entrées auxiliaires individualisées | Extraction traçable de référentiels complémentaires, distincts des 1 856 entrées du catalogue principal. |
| 25 | 24 critères de Definition of Ready | Libellés sources ordonnés ; l'export ne numérote pas individuellement chaque libellé, aucune attribution DOR arbitraire. |
| 26 | 8 familles de Quality Gates | Plages originales couvrant 40 contrôles annoncés ; fiches unitaires non disponibles. |

**Détail des référentiels auxiliaires individualisés :**

| Référentiel | Entrées retrouvées |
|---|---:|
| Objets de valeur | 40 |
| Agrégats candidats | 24 |
| Contraintes d'intégrité | 64 |
| Capacités natives Keycloak à qualifier | 40 |
| Parcours End-to-End | 32 |
| Definition of Done | 24 |
| Contraintes de non-régression | 24 |
| Contrôles documentaires | 16 |
| Matrices PRD (visibles sur 32 annoncées) | 8 |
| Politiques PRD (visibles sur 48 annoncées) | 6 |
| **Total** | **278** |

Cette extraction ne crée pas de nouveaux objets du catalogue principal. Les 40 capacités Keycloak désignent des capacités à tester sur la version réellement déployée, non des capacités observées. Les 24 agrégats ne sont pas des décisions physiques de persistance. Les contrôles et parcours ne constituent pas des résultats de test.

La préservation de l'historique impose de distinguer : (a) extraction verbatim ou structurée, (b) citation rapportée corroborée, (c) relation explicite de groupe, (d) rapprochement candidat et (e) qualification technique non réalisée. Les nouvelles correspondances ne doivent pas être converties automatiquement en exigences de développement.

### 12. Prochain ordre de reprise

1. Récupérer les familles visibles mais non exportées, en commençant par CAN-PERM et CAN-API (272 entrées).
2. Récupérer CAN-EVT (192 entrées), puis CAN-TST et CAN-AC non visibles (528 entrées).
3. Récupérer les autres référentiels partiels, dont les fiches unitaires des Quality Gates ; les sections finales de CONS-12 sont désormais retrouvées avec SRC-08.
4. Si les exports sont définitivement inaccessibles, soumettre une stratégie de reconstruction normative explicite : distinguer chaque formulation nouvelle de la restitution fidèle et obtenir sa validation.
5. Préparer la première livraison architecturale à partir des sources disponibles, avec le registre des réserves. L'achèvement exhaustif du mapping historique–canonique relève du PRD normatif exhaustif ; l'inventaire réel, les écarts techniques, les tests et la planification de réalisation ne doivent pas être anticipés.

Aucune modification de code, création de ticket, validation d'implémentation ou activation de politique n'a été effectuée dans cette révision.

### 13. Apport du nouvel export SRC-08 — révision 0.4.0

#### 13.1. Permissions et interfaces

L'export fournit les 18 familles de permissions (8 entrées chacune, soit 144) et les 8 familles d'interfaces (128 opérations annoncées au total). Cependant, les fiches individuelles ne sont pas dépliées. Le registre 28 conserve les familles, leurs effectifs et les responsabilités telles qu'affichées ; aucune répartition d'identifiants CAN-PERM ou CAN-API n'est déduite arbitrairement.

Le registre 29 extrait 16 codes représentatifs de permissions de la matrice initiale (SRC-08 l.1772–1788). Ils ne sont pas assimilés aux fiches unitaires du catalogue. Remember Me est couvert dans cette matrice par les préférences et politiques applicables, sans code représentatif attribué. Le registre 30 extrait 40 chemins candidats : 21 pour Security Service, 16 pour Identity Service et 3 contrats internes pour Project Management Service. Les identifiants canoniques des opérations ne sont pas affichés : ils restent non renseignés. Les chemins sont des propositions historiques, non des endpoints vérifiés.

Le registre 31 distingue 22 contrôleurs logiques (14 Security, 8 Identity), quatre opérations métier, treize interfaces protocolaires natives, sept besoins d'administration native et neuf décisions interservices. Il n'impose aucune création ou enveloppe REST supplémentaire.

La source confirme l'absence de nouvelles entrées individualisées de CAN-EVT, CAN-TST et CAN-AC au-delà des extraits de 0.3.0. Ainsi, les 864/1 856 entrées de base et 992 restant à récupérer demeurent inchangées.

#### 13.2. Référentiels documentaires récupérés dans la fin de CONS-12

| Référentiel | Individualisé dans SRC-08 §50–62 | Annoncé |
|---|---:|---:|
| Index directeur PlantUML | 32 | 32 |
| Livrables logiques | 40 | 40 |
| Phases de production | 8 | 8 |
| Niveaux de maturité | 8 | 8 |
| Concepts logiques documentaires | 32 | 32 |
| Contraintes documentaires prioritaires | 24 | 96 |
| Scénarios documentaires prioritaires | 18 | 96 |
| Décisions complémentaires COH-PRD | 20 | 20 |
| Annexes identifiées individuellement | 8 | 32 |
| Critères de clôture individualisés | 4 | 40 |
| **Total des références structurées** | **194** | — |

Ces 194 références sont distinctes des 1 856 entrées principales et des 278 entrées auxiliaires déjà structurées en v0.3.0. Les 56 plages de familles documentaires du registre 33 couvrent les paramètres, contraintes, scénarios, critères d'acceptation et annexes ; elles ne sont pas comptées comme des fiches normatives. Les noms de diagrammes ne sont pas des fichiers .puml produits, les titres des livrables ne sont pas des livrables générés et les critères ne sont pas des résultats de test.

#### 13.3. Organisation des trois livraisons : décision retrouvée

La validation utilisateur de SRC-08 l.10880 confirme la stratégie progressive hybride.

| Livraison | Document | Condition principale |
|---|---|---|
| 01 | PRD architectural consolidé | Sources effectivement disponibles, décisions validées et réserves explicites |
| 02 | PRD normatif exhaustif | Fiches enrichies, historique et correspondances complets et vérifiés |
| 03 | PRD différentiel de réalisation définitif | Inventaire réel, écarts démontrés et travaux justifiés, dépendances et qualification applicables |

La source indique explicitement au §65 (SRC-08) que la première livraison architecturale est productible à partir des sources disponibles. L'historique incomplet ne doit donc pas être traité comme une obligation d'attendre avant de préparer cette première livraison. Les 992 fiches manquantes doivent rester visibles dans les réserves et être traitées avant de prétendre à l'exhaustivité normative. Les contrôles documentaires de publication, la décision d'acceptation documentaire et la production effective du package restent distincts.

#### 13.4. Préparation de la livraison architecturale

L'organisation approuvée comporte un document directeur Word et six volumes logiques : référentiel normatif ; architecture technique ; analyse différentielle ; réalisation incrémentale ; qualification et acceptation ; annexes et traçabilité. Les diagrammes autonomes sont distribués séparément dans l'archive prévue ; les référentiels structurés seront préparés dans le format prévu, sans inventer les contenus absents.

La version 0.4.0 reste un dossier cumulatif de travail, non le package Word définitif. Elle prépare la livraison 01 et permet de poursuivre sa rédaction sans attendre la totalité des 992 fiches. Aucun statut technique ni aucun résultat de qualification n'est modifié. 
