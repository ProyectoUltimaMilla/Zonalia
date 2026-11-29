#!/bin/sh
# Arranca PostgreSQL con TLS (#26). Lo usan db (N2) y db-replica (N3).
# PostgreSQL exige que su llave privada sea del usuario postgres y nadie más la pueda leer;
# en Windows y macOS los archivos montados no traen esos permisos, por eso se copian aquí
# con los permisos correctos antes de arrancar. log_connections deja en el log de la base
# cada conexión con su usuario y si usó TLS (evidencia del #26). El certificado sale de infra/tls/certs/.
set -eu
if [ ! -f /tls/postgres.key ] || [ ! -f /tls/postgres.crt ]; then
    echo "Faltan infra/tls/certs/postgres.key y postgres.crt: corre infra/tls/crear_certificados.sh" >&2
    exit 1
fi
install -d -o postgres -g postgres -m 700 /var/lib/postgresql/tls
install -o postgres -g postgres -m 600 /tls/postgres.key /var/lib/postgresql/tls/postgres.key
install -o postgres -g postgres -m 644 /tls/postgres.crt /var/lib/postgresql/tls/postgres.crt
exec docker-entrypoint.sh "$@" \
    -c ssl=on \
    -c ssl_min_protocol_version=TLSv1.2 \
    -c log_connections=on \
    -c ssl_cert_file=/var/lib/postgresql/tls/postgres.crt \
    -c ssl_key_file=/var/lib/postgresql/tls/postgres.key
