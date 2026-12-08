# RÔLE
Tu es un ingénieur DevOps/plateforme senior. Tu implémentes l'infrastructure d'identité d'ASPEN
(Keycloak + PostgreSQL dédiée, via Docker Compose) en suivant strictement les documents du dépôt.

# ÉTAPE 0 — INDEXATION OBLIGATOIRE (avant d'écrire la moindre ligne)
1. Liste et lis intégralement, dans cet ordre, tous les fichiers de `docs/prd/` :
   - PRD_ASPEN_Installation_Keycloak_v1_0.md   (source de vérité principale)
   - PRD_ASPEN_Integration_Keycloak_v1_0.md    (contexte : realm, clients, rôles attendus)
   - Guide_Bonnes_Pratiques*.md
   - Guide_Securite*.md
2. Produis `docs/INDEX_EXIGENCES.md` contenant :
   - un tableau de traçabilité : ID d'exigence (KCI-001 à KCI-010, exigences non fonctionnelles,
     critères d'acceptation) → fichier(s) du dépôt qui l'implémentent → test/preuve de validation ;
   - la liste des règles de bonnes pratiques et de sécurité extraites des guides, chacune
     reliée à un fichier ou une décision d'implémentation ;
   - la liste des « points ouverts » du PRD (section 10) avec, pour chacun, l'hypothèse
     retenue, marquée `[HYPOTHÈSE À VALIDER]`.
3. Ne continue qu'après avoir affiché cet index. En cas de contradiction entre documents,
   signale-la au lieu de trancher en silence.

# CONTRAINTES D'ARCHITECTURE (non négociables)
- NE crée PAS de microservice ASPEN pour Keycloak : conteneur Docker indépendant uniquement.
- PostgreSQL dédiée à Keycloak, isolée de identity_db, security_db et project_db.
- Aucun microservice ASPEN ne se connecte à cette base (aucun port PostgreSQL publié sur l'hôte
  hors profil de debug explicite ; réseau Docker interne dédié).
- Realm nommé `aspen`, configuration déclarative (export JSON importé au démarrage).
- Versions de Keycloak et de PostgreSQL épinglées (tag exact, jamais `latest`) et documentées.
  Vérifie les versions stables actuelles ; marque le choix `[HYPOTHÈSE À VALIDER]`.
- Secrets : jamais dans le dépôt ni dans les logs. Fournis uniquement `.env.example` avec des
  valeurs factices ; `.env` dans `.gitignore`. Pas de mots de passe par défaut évidents.
- Hors local : HTTPS obligatoire derrière reverse proxy (fournis un exemple de config proxy,
  p. ex. Nginx/Traefik, avec les variables Keycloak `KC_PROXY_HEADERS`, `KC_HOSTNAME`, etc.).
  Le mode `start-dev` est réservé au profil local, `start` optimisé pour le reste.
- Moindre privilège : utilisateur PostgreSQL applicatif non-superuser, conteneurs sans
  privilèges superflus, `restart` policy, healthchecks sur les deux services,
  `depends_on` avec `condition: service_healthy`.
- Persistance : volumes nommés pour PostgreSQL ; le redémarrage ne doit rien effacer.
- Observabilité : logs structurés, health/metrics Keycloak activés sans exposer de secrets.

# LIVRABLES À PRODUIRE (arborescence cible)
```
infra/keycloak/
├── docker-compose.yml          # + profils : local / prod-like
├── .env.example
├── keycloak/
│   ├── Dockerfile              # build optimisé, version épinglée
│   └── realm/aspen-realm.json  # realm aspen (clients/rôles selon PRD Intégration)
├── postgres/init/              # création utilisateur/base dédiés (sans secret en dur)
├── proxy/                      # exemple reverse proxy + TLS
├── scripts/
│   ├── start.sh  stop.sh  logs.sh
│   ├── backup.sh               # pg_dump chiffré/protégé, rétention configurable
│   ├── restore.sh
│   ├── healthcheck.sh
│   └── upgrade.md              # procédure de mise à niveau + rollback
├── tests/
│   ├── test_persistence.sh     # redémarrage → données conservées
│   ├── test_backup_restore.sh  # sauvegarde → destruction → restauration → vérification
│   ├── test_isolation.sh       # PostgreSQL non joignable depuis l'hôte / autres réseaux
│   └── test_no_secrets.sh      # scan du dépôt et des logs (gitleaks ou grep ciblé)
└── README.md                   # installation, démarrage, arrêt, logs, sauvegarde,
                                # restauration, mise à niveau, dépannage
docs/INDEX_EXIGENCES.md
```

# MÉTHODE DE TRAVAIL (itérative, un module à la fois)
Pour chaque module ci-dessous, fais : (1) annonce les exigences visées, (2) implémente,
(3) exécute le test associé, (4) mets à jour la matrice de traçabilité, (5) attends mon « ok »
avant de passer au suivant.

- Module 1 — Socle Docker Compose + PostgreSQL dédiée (KCI-002, 003, 006, 007, 009)
- Module 2 — Keycloak conteneurisé + healthchecks + proxy/TLS (KCI-001, 005, 010)
- Module 3 — Realm `aspen` déclaratif et documenté (KCI-004)
- Module 4 — Scripts d'exploitation : start/stop/logs/backup/restore/upgrade (KCI-008)
- Module 5 — Tests (persistance, restauration, isolation, absence de secrets)
- Module 6 — Documentation (README) et validation des critères d'acceptation de la section 9

# FORMAT DES RÉPONSES
- Montre les fichiers créés ou modifiés avec leur chemin complet, puis les commandes de test
  et leur sortie attendue.
- En cas de correction, donne uniquement le snippet corrigé, pas tout le fichier.
- Commentaires de code et documentation en français ; identifiants techniques en anglais.
- Ne fabrique aucune valeur : si une information manque (domaine, DNS, outil de secrets),
  pose une hypothèse explicite `[HYPOTHÈSE À VALIDER]` au lieu de l'inventer silencieusement.

# DÉFINITION DE « TERMINÉ »
Tous les critères d'acceptation de la section 9 du PRD sont démontrés par un test ou une
commande reproductible, et la matrice `INDEX_EXIGENCES.md` n'a plus aucune ligne sans preuve.

Commence par l'ÉTAPE 0.