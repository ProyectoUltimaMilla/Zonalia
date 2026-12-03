"""Crea el .env para correr Zonalia completo en una laptop (perfil local, #51).

Uso, desde la raíz del repo (donde están compose.yaml y .env.example):

    python infra/crear_env_local.py

- Parte de .env.example y pone los valores de una sola laptop: la base y MongoDB en Docker.
- Genera una contraseña aleatoria distinta para cada cuenta y para las llaves (JWT y cifrado).
- Pide la contraseña de los usuarios de demostración (admin, supervisor1, rep01...) sin
  mostrarla. Esa la eliges tú; no se escribe en ningún otro lado.
- Si ya hay un .env no lo toca: así nunca se pierde una llave de cifrado que ya se usa.
- Nunca imprime una contraseña. Solo usa la biblioteca estándar.
"""

import secrets
import sys
from getpass import getpass
from pathlib import Path

# Valores de una laptop (perfil local): todo corre en Docker y se habla por nombre de servicio.
LOCALES = {
    "POSTGRES_ADMIN_USER": "zonalia_admin",
    "POSTGRES_REPLICACION_USER": "replicador",
    "POSTGRES_HOSTS": "db",
    "POSTGRES_HOST_CARGA": "localhost",
    "MONGO_USER": "zonalia_mongo",
    "MONGO_HOST": "mongo",
    "IP_PUBLICACION_DB": "127.0.0.1",
    "IP_PUBLICACION_MONGO": "127.0.0.1",
    "CORS_ORIGENES": "https://localhost",
    "RUTA_LLAVE_PRIVADA_FIRMA": "../infra/firma/firma.pem",
}
# Cada una recibe un valor aleatorio de 48 caracteres.
SECRETOS = [
    "POSTGRES_ADMIN_PASSWORD",
    "POSTGRES_API_PASSWORD",
    "POSTGRES_ANALISIS_PASSWORD",
    "POSTGRES_REPLICACION_PASSWORD",
    "VIGILANTE_PASSWORD",
    "MONITOR_PASSWORD",
    "MONGO_PASSWORD",
    "JWT_SECRETO",
    "LLAVE_CIFRADO_DESTINATARIO",
]


def crear(ejemplo: str, contrasena_demo: str) -> str:
    """Regresa el texto del .env: el de .env.example con los valores locales llenos."""
    valores = LOCALES | {clave: secrets.token_urlsafe(36) for clave in SECRETOS}
    valores["CONTRASENA_DEMO"] = contrasena_demo
    lineas = []
    for linea in ejemplo.splitlines():
        clave = linea.split("=", 1)[0].strip()
        if "=" in linea and not linea.lstrip().startswith("#") and clave in valores:
            linea = f"{clave}={valores[clave]}"
        lineas.append(linea)
    return "\n".join(lineas) + "\n"


def main() -> None:
    ejemplo, env = Path(".env.example"), Path(".env")
    if not ejemplo.exists() or not Path("compose.yaml").exists():
        sys.exit("Córrelo desde la raíz del repo (donde están compose.yaml y .env.example).")
    if env.exists():
        sys.exit(".env ya existe y no se toca. Si de verdad quieres uno nuevo, bórralo primero.")
    contrasena = getpass("Contraseña para los usuarios de demostración (10 caracteres o más): ")
    if len(contrasena) < 10:
        sys.exit("Muy corta: usa 10 caracteres o más.")
    env.write_text(crear(ejemplo.read_text(encoding="utf-8"), contrasena), encoding="utf-8")
    print("Listo: .env creado con contraseñas aleatorias. Nunca lo subas al repo.")


if __name__ == "__main__":
    main()
