#!/bin/sh
# restaurar_mongo.sh (#39)
# Restaura un respaldo de mongodump en la base NUEVA "zonalia_restaurada" y compara los
# documentos por colección con "zonalia". Se corre dentro del contenedor de MongoDB:
#
#   docker compose exec -T mongo sh /etc/zonalia-respaldos/restaurar_mongo.sh /respaldos/ARCHIVO.archive.gz
set -eu

ARCHIVO="${1:?Falta el archivo .archive.gz}"
URI="mongodb://${MONGO_INITDB_ROOT_USERNAME}:${MONGO_INITDB_ROOT_PASSWORD}@localhost:27017/?authSource=admin"

mongosh --quiet "$URI" --eval 'db.getSiblingDB("zonalia_restaurada").dropDatabase()' >/dev/null
mongorestore --quiet --uri="$URI" --archive="$ARCHIVO" --gzip \
    --nsFrom='zonalia.*' --nsTo='zonalia_restaurada.*'

mongosh --quiet "$URI" --eval '
const o = db.getSiblingDB("zonalia"), d = db.getSiblingDB("zonalia_restaurada");
let malas = 0;
print("coleccion|zonalia|zonalia_restaurada|resultado");
for (const c of o.getCollectionNames().sort()) {
  if (c === "monitoreo") continue;  // el monitoreo escribe cada minuto y su TTL borra solo
  const a = o.getCollection(c).countDocuments(), b = d.getCollection(c).countDocuments();
  if (a !== b) malas++;
  print(`${c}|${a}|${b}|${a === b ? "igual" : "DIFERENTE"}`);
}
if (malas) { print(`OJO: ${malas} colecciones con conteos distintos`); quit(1); }
print("OK: todos los conteos son iguales");
'
