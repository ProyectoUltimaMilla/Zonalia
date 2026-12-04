"""Acceso a los usuarios de la base. La API depende de la interfaz, no de PostgreSQL."""

import os
from dataclasses import dataclass
from typing import Protocol

import psycopg


@dataclass(frozen=True)
class UsuarioGuardado:
    usuario_id: int
    nombre_usuario: str
    hash_contrasena: str
    rol: str
    activo: bool


class RepositorioUsuarios(Protocol):
    def buscar_por_nombre(self, nombre_usuario: str) -> UsuarioGuardado | None: ...

    def esta_activo(self, usuario_id: int) -> bool: ...


class RepositorioUsuariosPostgres:
    """Lee la tabla usuario con una consulta parametrizada (nunca se arma SQL con texto)."""

    def __init__(self, conninfo: str) -> None:
        self._conninfo = conninfo

    def buscar_por_nombre(self, nombre_usuario: str) -> UsuarioGuardado | None:
        with psycopg.connect(self._conninfo) as conexion:
            fila = conexion.execute(
                "SELECT usuario_id, nombre_usuario, hash_contrasena, rol, activo "
                "FROM usuario WHERE nombre_usuario = %s",
                (nombre_usuario,),
            ).fetchone()
        return UsuarioGuardado(*fila) if fila else None

    def esta_activo(self, usuario_id: int) -> bool:
        """True solo si el usuario existe y sigue activo (#96). Busca por llave primaria."""
        with psycopg.connect(self._conninfo) as conexion:
            fila = conexion.execute(
                "SELECT activo FROM usuario WHERE usuario_id = %s", (usuario_id,)
            ).fetchone()
        return bool(fila and fila[0])


def opciones_llave() -> str | None:
    """Manda la llave de cifrado del destinatario (#33) como variable de la sesión.

    La llave nunca se guarda en la base: solo viaja en cada conexión de la API.
    """
    llave = os.environ.get("LLAVE_CIFRADO_DESTINATARIO", "")
    return f"-c zonalia.llave_cifrado={llave}" if llave else None


def conninfo_desde_entorno() -> str:
    """Arma la conexión con las variables del .env.

    POSTGRES_HOSTS trae N2 y N3 (#25). libpq los prueba en orden y se queda con el que
    acepta escrituras (target_session_attrs=read-write): si N2 se cae y el vigilante
    promueve a N3, la API sigue sin cambiar nada. connect_timeout evita esperar mucho
    a un nodo apagado; son 10 segundos porque por la VPN, con N2 en solo lectura,
    libpq prueba N2 y luego N3, y 3 segundos a veces no alcanzaban (prueba del 3 dic).
    """
    hosts = ",".join(h.strip() for h in os.environ.get("POSTGRES_HOSTS", "localhost").split(","))
    return psycopg.conninfo.make_conninfo(
        host=hosts,
        target_session_attrs="read-write",
        connect_timeout=int(os.environ.get("POSTGRES_TIMEOUT", "10")),
        dbname=os.environ.get("POSTGRES_DB", "zonalia"),
        user=os.environ.get("POSTGRES_API_USER", ""),
        password=os.environ.get("POSTGRES_API_PASSWORD", ""),
        options=opciones_llave(),
        # TLS (#26): en N1 se verifica el certificado de la base con la CA interna.
        sslmode=os.environ.get("POSTGRES_SSLMODE", "prefer"),
        sslrootcert=os.environ.get("POSTGRES_SSLROOTCERT") or None,
    )
