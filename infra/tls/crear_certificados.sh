#!/bin/sh
# Crea la CA interna de Zonalia y los certificados de Nginx (N1) y PostgreSQL (N2 y N3) (#26).
# Todo queda en infra/tls/certs/, que nunca se sube (.gitignore bloquea *.key y *.crt).
#
# Se corre dentro de un contenedor para que sea igual en Windows y en macOS (desde la raíz del repo):
#   docker run --rm -v "${PWD}/infra/tls:/tls" -w /tls postgres:16 sh crear_certificados.sh
#
# Si la CA ya existe, la reutiliza: así los certificados nuevos siguen siendo de la misma CA.
set -eu

DIR=certs
DIAS_CA=1825
DIAS=397
mkdir -p "$DIR"
cd "$DIR"

# 1. La CA interna: firma los demás certificados. Las extensiones -addext dicen que es una CA
#    y que solo sirve para firmar; Python 3.13, Android y los navegadores rechazan una CA sin ellas. Su llave privada (ca.key) solo la guarda
#    quien administra la CA (Arturo) y nunca se copia a los nodos.
if [ ! -f ca.key ]; then
    openssl req -x509 -newkey rsa:4096 -sha256 -nodes -days "$DIAS_CA" \
        -keyout ca.key -out ca.crt -subj "/O=Zonalia/CN=Zonalia CA interna" \
        -addext "basicConstraints=critical,CA:TRUE" \
        -addext "keyUsage=critical,keyCertSign,cRLSign" \
        -addext "subjectKeyIdentifier=hash"
    echo "CA creada: ca.crt"
else
    echo "CA existente: se reutiliza ca.crt"
fi

# 2. Un certificado firmado por la CA. $1 = nombre del archivo, $2 = CN, $3 = nombres e IP válidos.
firmar() {
    openssl req -newkey rsa:2048 -sha256 -nodes -keyout "$1.key" -out "$1.csr" -subj "/O=Zonalia/CN=$2"
    printf "subjectAltName=%s\nbasicConstraints=CA:FALSE\nextendedKeyUsage=serverAuth\nkeyUsage=critical,digitalSignature,keyEncipherment\nsubjectKeyIdentifier=hash\nauthorityKeyIdentifier=keyid\n" "$3" > "$1.ext"
    openssl x509 -req -in "$1.csr" -CA ca.crt -CAkey ca.key -CAcreateserial -days "$DIAS" -sha256 \
        -extfile "$1.ext" -out "$1.crt"
    rm -f "$1.csr" "$1.ext"
    echo "Certificado creado: $1.crt ($3)"
}

# Nginx en N1: el nombre de la web y la IP de N1 en la VPN.
firmar nginx zonalia.local "DNS:zonalia.local,DNS:localhost,IP:10.10.0.1,IP:127.0.0.1"
# PostgreSQL: el mismo certificado sirve en N2 y en N3, porque N3 puede volverse primario (#25).
firmar postgres db.zonalia.local "DNS:db.zonalia.local,DNS:localhost,DNS:db,DNS:db-replica,IP:10.10.0.2,IP:10.10.0.3,IP:127.0.0.1"

chmod 600 ./*.key
openssl verify -CAfile ca.crt nginx.crt postgres.crt
