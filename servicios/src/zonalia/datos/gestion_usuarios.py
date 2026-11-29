"""Altas, cambios y consulta de usuarios y repartidores (#28).

Nunca se borra un usuario: se desactiva (activo = false). Así su historial, sus rutas y sus
entregas siguen apuntando a alguien, y la cuenta de la API ni siquiera tiene permiso de DELETE
(009_roles.sql). Todo el SQL va parametrizado.
"""

from collections.abc import Callable
from dataclasses import dataclass
from datetime import date
from typing import Any

import psycopg
from psycopg import sql

from zonalia.dominio.errores import UsuarioDuplicadoError, UsuarioNoEncontradoError

_SELECT_USUARIO = (
    "SELECT u.usuario_id, u.nombre_usuario, u.nombre_completo, u.rol, u.activo, "
    "r.zona_id, r.capacidad_diaria "
    "FROM usuario u LEFT JOIN repartidor r ON r.usuario_id = u.usuario_id "
)


@dataclass(frozen=True)
class Usuario:
    usuario_id: int
    nombre_usuario: str
    nombre_completo: str
    rol: str
    activo: bool
    zona_id: int | None = None
    capacidad_diaria: int | None = None


@dataclass(frozen=True)
class RepartidorConCarga:
    usuario_id: int
    nombre_completo: str
    zona_id: int
    capacidad_diaria: int
    carga_del_dia: int


class RepositorioGestionUsuarios:
    def __init__(self, conectar: Callable[[], Any]) -> None:
        self._conectar = conectar

    def listar(self) -> list[Usuario]:
        with self._conectar() as conexion:
            filas = conexion.execute(_SELECT_USUARIO + "ORDER BY u.usuario_id").fetchall()
        return [Usuario(*fila) for fila in filas]

    def obtener(self, usuario_id: int) -> Usuario:
        with self._conectar() as conexion:
            return self._obtener(conexion, usuario_id)

    def crear(
        self,
        nombre_usuario: str,
        nombre_completo: str,
        hash_contrasena: str,
        rol: str,
        zona_id: int | None,
        capacidad_diaria: int | None,
    ) -> Usuario:
        """Crea el usuario y, si es repartidor, su fila en repartidor, en una transacción."""
        try:
            with self._conectar() as conexion:
                usuario_id = conexion.execute(
                    "INSERT INTO usuario (nombre_usuario, nombre_completo, hash_contrasena, rol) "
                    "VALUES (%s, %s, %s, %s) RETURNING usuario_id",
                    (nombre_usuario, nombre_completo, hash_contrasena, rol),
                ).fetchone()[0]
                if rol == "repartidor":
                    conexion.execute(
                        "INSERT INTO repartidor (usuario_id, zona_id, capacidad_diaria) "
                        "VALUES (%s, %s, %s)",
                        (usuario_id, zona_id, capacidad_diaria),
                    )
                return self._obtener(conexion, usuario_id)
        except psycopg.errors.UniqueViolation as error:
            raise UsuarioDuplicadoError(f"Ya existe el usuario {nombre_usuario}") from error

    def actualizar(self, usuario_id: int, cambios: dict[str, Any]) -> Usuario:
        """Cambia solo los campos que llegan. activo=False es la baja (no se borra)."""
        columnas_usuario = {"nombre_completo", "activo", "hash_contrasena"}
        columnas_repartidor = {"zona_id", "capacidad_diaria"}
        with self._conectar() as conexion:
            actual = self._obtener(conexion, usuario_id)
            de_usuario = {k: v for k, v in cambios.items() if k in columnas_usuario}
            de_repartidor = {k: v for k, v in cambios.items() if k in columnas_repartidor}
            for columna, valor in de_usuario.items():
                # El nombre de la columna sale de la lista fija de arriba, nunca del usuario.
                conexion.execute(
                    sql.SQL("UPDATE usuario SET {} = %s WHERE usuario_id = %s").format(
                        sql.Identifier(columna)
                    ),
                    (valor, usuario_id),
                )
            if de_repartidor and actual.rol == "repartidor":
                for columna, valor in de_repartidor.items():
                    conexion.execute(
                        sql.SQL("UPDATE repartidor SET {} = %s WHERE usuario_id = %s").format(
                            sql.Identifier(columna)
                        ),
                        (valor, usuario_id),
                    )
            return self._obtener(conexion, usuario_id)

    def repartidores(self, zona_id: int | None, fecha: date) -> list[RepartidorConCarga]:
        """Repartidores activos con su carga del día; la pantalla de asignación la usa (#40)."""
        with self._conectar() as conexion:
            filas = conexion.execute(
                "SELECT u.usuario_id, u.nombre_completo, r.zona_id, r.capacidad_diaria, "
                "carga_repartidor(u.usuario_id, %(fecha)s) "
                "FROM repartidor r JOIN usuario u ON u.usuario_id = r.usuario_id "
                "WHERE u.activo AND (%(zona)s::smallint IS NULL OR r.zona_id = %(zona)s) "
                "ORDER BY r.zona_id, u.nombre_completo",
                {"zona": zona_id, "fecha": fecha},
            ).fetchall()
        return [RepartidorConCarga(*fila) for fila in filas]

    @staticmethod
    def _obtener(conexion: Any, usuario_id: int) -> Usuario:
        fila = conexion.execute(
            _SELECT_USUARIO + "WHERE u.usuario_id = %s", (usuario_id,)
        ).fetchone()
        if fila is None:
            raise UsuarioNoEncontradoError(f"El usuario {usuario_id} no existe")
        return Usuario(*fila)
