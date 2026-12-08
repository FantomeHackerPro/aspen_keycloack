FROM postgres:18.7-alpine3.24

# Le script est copié dans l'image (et non bind-monté) pour garantir son mode
# d'exécution sous Windows/macOS où les bind mounts peuvent mal propager +x.
COPY init/01-keycloak-db.sh /docker-entrypoint-initdb.d/01-keycloak-db.sh
RUN chmod +x /docker-entrypoint-initdb.d/01-keycloak-db.sh
