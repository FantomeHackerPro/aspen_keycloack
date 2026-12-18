# syntax=docker/dockerfile:1

# ASPEN Keycloak — image dédiée au déploiement Render (runtime Docker).
# Différences avec keycloak/Dockerfile (usage Docker Compose local) :
#   - le realm est copié DANS l'image (Render n'a pas de volume monté ici) ;
#   - Keycloak écoute sur le port 10000 attendu par Render ;
#   - TLS est terminé par Render : HTTP en interne + en-têtes X-Forwarded ;
#   - la commande de démarrage est fixée dans l'image (start --optimized --import-realm).
# Réglages Render : Dockerfile Path = ./Dockerfile.render, contexte = racine du dépôt (.).

FROM quay.io/keycloak/keycloak:26.8.2 AS builder

# Options BUILD-TIME : figées par `kc.sh build`, donc à définir ici et non au démarrage.
# KC_FEATURES_DISABLED reprend la réduction de surface du docker-compose (GAP-PUB-01).
ENV KC_HEALTH_ENABLED=true \
    KC_METRICS_ENABLED=true \
    KC_DB=postgres \
    KC_FEATURES_DISABLED="identity-brokering-api,twitter-broker"

WORKDIR /opt/keycloak
RUN /opt/keycloak/bin/kc.sh build

FROM quay.io/keycloak/keycloak:26.8.2
COPY --from=builder /opt/keycloak/ /opt/keycloak/

# Realm importé au premier démarrage (ignoré ensuite si le realm existe déjà en base).
COPY --chown=1000:0 keycloak/realm/aspen-realm.json /opt/keycloak/data/import/aspen-realm.json

# Options RUNTIME.
ENV KC_HTTP_ENABLED=true \
    KC_HTTP_PORT=10000 \
    KC_PROXY_HEADERS=xforwarded \
    KC_HOSTNAME_STRICT=true \
    KC_LOG_CONSOLE_OUTPUT=json \
    KC_SPI_STICKY_SESSION_ENCODER_INFINISPAN_SHOULD_ATTACH_ROUTE=false \
    JAVA_OPTS_KC_HEAP="-XX:MaxRAMPercentage=70 -XX:InitialRAMPercentage=50"

# À fournir dans Render : KC_HOSTNAME (https://<service>.onrender.com), KC_DB_URL,
# KC_DB_USERNAME, KC_DB_PASSWORD, KC_BOOTSTRAP_ADMIN_USERNAME, KC_BOOTSTRAP_ADMIN_PASSWORD.
EXPOSE 10000

# L'ENTRYPOINT de l'image officielle est déjà /opt/keycloak/bin/kc.sh.
CMD ["start", "--optimized", "--import-realm"]
