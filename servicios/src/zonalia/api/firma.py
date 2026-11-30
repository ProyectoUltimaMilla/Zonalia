"""Firma digital de las fotos de evidencia con Ed25519 (#27).

Al confirmar una entrega se calcula la huella SHA-256 de la foto y la API la firma con su
llave privada. Para verificar: se recalcula la huella de la foto guardada y se comprueba la
firma con la llave pública. Si alguien cambia la foto o la huella, la verificación falla.

La llave privada vive en un archivo fuera del repo (RUTA_LLAVE_PRIVADA_FIRMA). Para crearla:
    python -m zonalia.api.firma ruta/a/firma_ed25519.pem
"""

import base64
import hashlib
import os
import sys
from functools import lru_cache
from pathlib import Path

from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric.ed25519 import (
    Ed25519PrivateKey,
    Ed25519PublicKey,
)


def huella(contenido: bytes) -> str:
    return hashlib.sha256(contenido).hexdigest()


def firmar(llave: Ed25519PrivateKey, huella_hex: str) -> str:
    return base64.b64encode(llave.sign(huella_hex.encode())).decode()


def verificar(publica: Ed25519PublicKey, huella_hex: str, firma_b64: str) -> bool:
    try:
        publica.verify(base64.b64decode(firma_b64), huella_hex.encode())
    except (InvalidSignature, ValueError):
        return False
    return True


@lru_cache
def llave_privada() -> Ed25519PrivateKey:
    ruta = os.environ.get("RUTA_LLAVE_PRIVADA_FIRMA", "")
    if not ruta or not Path(ruta).exists():
        raise RuntimeError("Falta RUTA_LLAVE_PRIVADA_FIRMA o el archivo de la llave no existe")
    llave = serialization.load_pem_private_key(Path(ruta).read_bytes(), password=None)
    if not isinstance(llave, Ed25519PrivateKey):
        raise RuntimeError("La llave de firma no es Ed25519")
    return llave


def crear_llave(ruta: Path) -> None:  # pragma: no cover
    llave = Ed25519PrivateKey.generate()
    ruta.write_bytes(
        llave.private_bytes(
            serialization.Encoding.PEM,
            serialization.PrivateFormat.PKCS8,
            serialization.NoEncryption(),
        )
    )
    ruta.chmod(0o600)
    print(f"Llave creada en {ruta}. Nunca la subas al repo.")


if __name__ == "__main__":  # pragma: no cover
    crear_llave(Path(sys.argv[1] if len(sys.argv) > 1 else "firma_ed25519.pem"))
