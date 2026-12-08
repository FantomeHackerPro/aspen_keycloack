# syntax=docker/dockerfile:1

# Image Keycloak officielle épinglée. Le build intermédiaire active les endpoints
# health/metrics (options build-time) avant de copier l'installation optimisée.
FROM quay.io/keycloak/keycloak:26.8.2 AS builder

ENV KC_HEALTH_ENABLED=true \
    KC_METRICS_ENABLED=true \
    KC_DB=postgres

WORKDIR /opt/keycloak
RUN /opt/keycloak/bin/kc.sh build

FROM quay.io/keycloak/keycloak:26.8.2
COPY --from=builder /opt/keycloak/ /opt/keycloak/

# Healthcheck sans curl : l'image officielle est minimaliste et ne contient pas curl.
COPY --chown=1000:0 keycloak/healthcheck.sh /opt/keycloak/bin/keycloak-healthcheck.sh
