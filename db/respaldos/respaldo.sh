#!/bin/sh
# respaldo.sh (#39)
# Corre dentro del servicio "respaldo" del compose (perfil n2), que usa la imagen de
# PostgreSQL 16 para tener pg_dump y pg_basebackup de la misma versión que la base.
#
# Cada RESPALDO_HORAS (24 por omisión):
#   - Respaldo lógico con pg_dump (formato custom, comprimido): /respaldos/AAAA-MM-DD_HHMM_zonalia.dump
#   - Los domingos, además, un respaldo base con pg_basebackup (copia física de toda la base):
#     /respaldos/base_AAAA-MM-DD/
#   - Borra lo que tenga más de RESPALDO_DIAS días (7 por omisión).
#
# La conexión usa las variables PG* del compose: TLS verify-full con la CA interna (#26) y la
# cuenta de administración, porque pg_basebackup necesita permiso de replicación.
# Con RESPALDO_UNA_VEZ=1 hace un solo respaldo y termina (para probarlo a mano).
set -eu

HORAS="${RESPALDO_HORAS:-24}"
DIAS="${RESPALDO_DIAS:-7}"
DESTINO=/respaldos

respaldar() {
    marca=$(date +%Y-%m-%d_%H%M)
    archivo="$DESTINO/${marca}_zonalia.dump"
    # Se escribe con otro nombre y se renombra al final: un respaldo a medias nunca parece bueno.
    pg_dump --format=custom --compress=6 --file="$archivo.tmp" "$PGDATABASE"
    mv "$archivo.tmp" "$archivo"
    echo "$(date '+%F %T') respaldo lógico: $archivo ($(du -h "$archivo" | cut -f1))"

    if [ "$(date +%u)" = "7" ] || [ "${RESPALDO_BASE:-0}" = "1" ]; then
        base="$DESTINO/base_$(date +%Y-%m-%d)"
        if [ ! -d "$base" ]; then
            pg_basebackup --pgdata="$base" --format=tar --gzip --wal-method=stream --checkpoint=fast
            echo "$(date '+%F %T') respaldo base: $base ($(du -sh "$base" | cut -f1))"
        fi
    fi

    find "$DESTINO" -maxdepth 1 -name '*_zonalia.dump' -mtime +"$DIAS" -exec rm -f {} +
    find "$DESTINO" -maxdepth 1 -type d -name 'base_*' -mtime +"$DIAS" -exec rm -rf {} +
}

until pg_isready --quiet; do sleep 5; done
while true; do
    respaldar
    [ "${RESPALDO_UNA_VEZ:-0}" = "1" ] && exit 0
    sleep $((HORAS * 3600))
done
