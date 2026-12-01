#!/bin/sh
# respaldo_mongo.sh (#39)
# Corre dentro del servicio "respaldo-mongo" del compose (perfil n4), con la imagen de
# MongoDB 7 que ya trae mongodump. Cada RESPALDO_HORAS guarda la base "zonalia" en un
# solo archivo comprimido: /respaldos/AAAA-MM-DD_HHMM_mongo.archive.gz
# Con RESPALDO_UNA_VEZ=1 hace un solo respaldo y termina.
set -eu

HORAS="${RESPALDO_HORAS:-24}"
DIAS="${RESPALDO_DIAS:-7}"
URI="mongodb://${MONGO_USER}:${MONGO_PASSWORD}@${MONGO_HOST}:27017/?authSource=admin"

until mongosh --quiet "$URI" --eval 'db.adminCommand("ping")' >/dev/null 2>&1; do sleep 5; done
while true; do
    archivo="/respaldos/$(date +%Y-%m-%d_%H%M)_mongo.archive.gz"
    mongodump --quiet --uri="$URI" --db=zonalia --archive="$archivo.tmp" --gzip
    mv "$archivo.tmp" "$archivo"
    echo "$(date '+%F %T') respaldo de MongoDB: $archivo ($(du -h "$archivo" | cut -f1))"
    find /respaldos -maxdepth 1 -name '*_mongo.archive.gz' -mtime +"$DIAS" -exec rm -f {} +
    [ "${RESPALDO_UNA_VEZ:-0}" = "1" ] && exit 0
    sleep $((HORAS * 3600))
done
