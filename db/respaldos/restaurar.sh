#!/bin/sh
# restaurar.sh (#39)
# Restaura un respaldo de pg_dump en una base NUEVA y vacía, y compara sus conteos con la
# base de origen. Se corre dentro del contenedor de la base:
#
#   docker compose exec -T db sh /etc/zonalia-respaldos/restaurar.sh /respaldos/ARCHIVO.dump
#
# Nunca toca la base "zonalia": restaura en "zonalia_restaurada" (o el nombre del 2.º
# parámetro) y, si los conteos son iguales, la deja para revisarla. Para recuperar de verdad
# después de perder N2 y N3, ver docs/bd/monitoreo-respaldos.md.
set -eu

ARCHIVO="${1:?Falta el archivo .dump}"
DESTINO="${2:-zonalia_restaurada}"
ORIGEN="${POSTGRES_DB:-zonalia}"
USUARIO="${POSTGRES_USER:?Falta POSTGRES_USER}"

[ -f "$ARCHIVO" ] || { echo "No existe $ARCHIVO" >&2; exit 1; }

inicio=$(date +%s)
dropdb --if-exists -U "$USUARIO" "$DESTINO"
createdb -U "$USUARIO" "$DESTINO"
pg_restore -U "$USUARIO" -d "$DESTINO" --exit-on-error "$ARCHIVO"
fin=$(date +%s)
echo "Restaurado $ARCHIVO en $DESTINO en $((fin - inicio)) s"

psql -U "$USUARIO" -d "$ORIGEN" -At -F '|' -f /etc/zonalia-respaldos/conteos.sql > /tmp/conteo_origen
psql -U "$USUARIO" -d "$DESTINO" -At -F '|' -f /etc/zonalia-respaldos/conteos.sql > /tmp/conteo_destino

echo "tabla|$ORIGEN|$DESTINO|resultado"
diferentes=0
while IFS='|' read -r tabla n_origen; do
    n_destino=$(grep "^$tabla|" /tmp/conteo_destino | cut -d'|' -f2)
    if [ "$n_origen" = "$n_destino" ]; then
        resultado=igual
    else
        resultado=DIFERENTE
        diferentes=$((diferentes + 1))
    fi
    echo "$tabla|$n_origen|$n_destino|$resultado"
done < /tmp/conteo_origen

if [ "$diferentes" -gt 0 ]; then
    echo "OJO: $diferentes tablas con conteos distintos (¿hubo cambios después del respaldo?)" >&2
    exit 1
fi
echo "OK: todos los conteos son iguales"
