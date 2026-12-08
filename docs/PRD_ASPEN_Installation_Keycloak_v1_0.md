ASPEN | PRODUCT REQUIREMENTS DOCUMENT 

# **ASPEN** 

## **INSTALLATION ET DÉPLOIEMENT DE KEYCLOAK** 

_Infrastructure d’identité, conteneurisation et PostgreSQL dédiée_ 

_Version 1.0 — Base de travail à valider_ 

_8 décembre 2026_ 

ASPEN — PRD v1.0 

ASPEN | PRODUCT REQUIREMENTS DOCUMENT 

### **Fiche de contrôle** 

Produit : ASPEN — plateforme web de gestion et simulation de projets Statut : base de travail à valider avant implémentation Référence : PRD ASPEN — Intégration de Keycloak v1.0 et décisions d’architecture consolidées. 

### **1. Résumé exécutif** 

Ce PRD définit l’installation et l’exploitation de Keycloak pour ASPEN. Keycloak est un serveur d’identité externe aux trois microservices ASPEN. Il est déployé comme composant d’infrastructure autonome, accompagné d’une base PostgreSQL dédiée. 

### **2. Décision d’architecture : conteneur ou microservice ?** 

Il ne faut PAS créer un microservice ASPEN supplémentaire pour Keycloak. Keycloak est déjà un serveur applicatif autonome : il sera exécuté dans un conteneur Docker indépendant. PostgreSQL est une dépendance de persistance, pas un microservice métier. En local, PostgreSQL peut également être un conteneur Docker géré par Docker Compose ; en production, une base managée ou une instance dédiée pourra être retenue selon l’architecture d’exploitation. 

### **3. Architecture de déploiement** 

#### **Composants** 

- **Keycloak :** Serveur IAM autonome, conteneur Docker, realm aspen. 

- **PostgreSQL Keycloak :** Base dédiée, isolée de identity_db, security_db et project_db. 

- **Docker Compose :** Orchestration locale des conteneurs, réseau et volumes persistants. 

- **Reverse proxy/TLS :** Exposition sécurisée des endpoints hors environnement local ; détails à confirmer. 

### **4. Objectifs** 

- Installation reproductible de Keycloak. 

- Persistance des données dans PostgreSQL dédiée. 

- Isolation réseau et logique de la base Keycloak. 

- Documentation du démarrage, arrêt, configuration, sauvegarde, restauration et mise à niveau. 

- Fourniture d’un environnement local utilisable par les équipes frontend et backend. 

### **5. Hors périmètre** 

- Création d’un microservice ASPEN qui encapsule Keycloak. 

- Accès SQL à la base Keycloak depuis les microservices ASPEN. 

- Architecture Kubernetes, multi-région ou haute disponibilité non arbitrée. 

ASPEN — PRD v1.0 

ASPEN | PRODUCT REQUIREMENTS DOCUMENT 

- Implémentation des parcours OIDC frontend et de la validation JWT backend, couverts par deux PRD distincts. 

### **6. Exigences fonctionnelles** 

- KCI-001 — MustKeycloak est déployé dans un conteneur Docker indépendant des trois microservices ASPEN ; le serveur démarre et expose ses endpoints. 

- KCI-002 — MustUne base PostgreSQL dédiée est configurée et utilisée exclusivement par Keycloak. 

- KCI-003 — MustLes données sont persistées dans un volume ou stockage durable ; le redémarrage ne les efface pas. 

- KCI-004 — MustLe realm ASPEN est nommé aspen et sa configuration est documentée. 

- KCI-005 — MustLes secrets sont fournis hors du code source et ne sont jamais journalisés. 

- KCI-006 — MustLes versions Keycloak et PostgreSQL sont épinglées et documentées. 

- KCI-007 — MustDocker Compose fournit une installation locale reproductible. 

- KCI-008 — MustLes procédures de sauvegarde et restauration sont documentées et testées. 

- KCI-009 — MustLes accès réseau à PostgreSQL sont limités ; aucun microservice ASPEN ne s’y connecte. 

- KCI-010 — MustLes endpoints exposés hors local utilisent HTTPS et une configuration proxy documentée. 

### **7. Exigences non fonctionnelles** 

- Sécurité : moindre privilège, réseau privé, secrets protégés. 

- Disponibilité : une panne Keycloak empêche les nouvelles authentifications sans corrompre les données métier. 

- Observabilité : logs structurés, état de santé et métriques sans secrets. 

- Maintenabilité : configuration déclarative, versions épinglées et procédure de mise à niveau. 

- Protection des données : sauvegardes protégées, accès restreints et conservation définie. 

### **8. Livrables** 

- Fichiers Docker Compose et configuration associée. 

- Conteneur Keycloak et PostgreSQL dédiée. 

- Configuration initiale du realm aspen. 

- Modèle de variables/secrets d’environnement sans secrets réels. 

- Guide d’installation, démarrage, arrêt, logs, sauvegarde, restauration et mise à niveau. 

- Résultats des tests de persistance et de restauration. 

### **9. Critères d’acceptation** 

- Keycloak et PostgreSQL démarrent selon le guide. 

- Le realm aspen est accessible. 

- Les données survivent au redémarrage. 

- Aucun service ASPEN n’accède à la base Keycloak. 

ASPEN — PRD v1.0 

ASPEN | PRODUCT REQUIREMENTS DOCUMENT 

- Les secrets sont absents du dépôt et des logs. 

- Une sauvegarde et une restauration sont validées. 

### **10. Points ouverts** 

- Version exacte de Keycloak et calendrier de mise à niveau. 

- Version PostgreSQL et choix instance/base dédiée. 

- URLs, DNS, reverse proxy et terminaison TLS par environnement. 

- Haute disponibilité et stratégie de sauvegarde en production. 

- Outil de gestion des secrets. 

- Mode de provisioning de la configuration du realm. 

ASPEN — PRD v1.0 

