"""Guardado de un manifiesto importado (#30) en PostgreSQL.

Todo va en una transacción: el manifiesto, sus paquetes y sus destinatarios. Si algo falla,
no queda nada a medias. El trigger de 008_cifrado.sql cifra teléfono y dirección al guardar,
y el de 006_triggers.sql anota en el historial quién importó cada paquete.
"""

from collections.abc import Callable
from dataclasses import dataclass, field
from typing import Any

import pandas as pd
import psycopg

from zonalia.dominio.errores import ZonaliaError
from zonalia.dominio.modelos import Colonia


class ManifiestoRepetidoError(ZonaliaError):
    """Ese archivo ya se importó para esa paquetería."""


class ManifiestoSinPaquetesNuevosError(ZonaliaError):
    """Todas las guías ya estaban en la base: no se guarda un manifiesto vacío."""

    def __init__(self, ya_registradas: list[str]) -> None:
        super().__init__("Todas las guías del archivo ya estaban registradas")
        self.ya_registradas = ya_registradas


@dataclass
class ManifiestoGuardado:
    manifiesto_id: int
    guardados: int
    # Guías que ya estaban en la base (de otro manifiesto): no se guardan otra vez.
    ya_registradas: list[str] = field(default_factory=list)


class RepositorioManifiestos:
    def __init__(self, conectar: Callable[[], Any]) -> None:
        self._conectar = conectar

    def catalogo(self) -> list[Colonia]:
        """Las colonias con su zona, desde la base (la misma tabla que usa el generador)."""
        with self._conectar() as conexion:
            filas = conexion.execute(
                "SELECT colonia_id, codigo_postal, nombre, tipo_asentamiento, zona_id FROM colonia"
            ).fetchall()
        return [Colonia(*fila) for fila in filas]

    def guardar(
        self, aceptados: pd.DataFrame, paqueteria_id: int, archivo: str, usuario_id: int
    ) -> ManifiestoGuardado:
        fecha = str(aceptados["fecha_recepcion"].min())
        with self._conectar() as conexion:
            conexion.execute(
                "SELECT set_config('zonalia.usuario_id', %s, true)", (str(usuario_id),)
            )
            try:
                manifiesto_id = conexion.execute(
                    "INSERT INTO manifiesto (paqueteria_id, fecha_recepcion, archivo_nombre, "
                    "importado_por) VALUES (%s, %s, %s, %s) RETURNING manifiesto_id",
                    (paqueteria_id, fecha, archivo, usuario_id),
                ).fetchone()[0]
            except psycopg.errors.UniqueViolation as error:
                raise ManifiestoRepetidoError(
                    f"El archivo {archivo} ya se importó para esta paquetería"
                ) from error

            guardados, ya_registradas = 0, []
            for fila in aceptados.itertuples(index=False):
                nuevo = conexion.execute(
                    "INSERT INTO paquete (zona_id, colonia_id, manifiesto_id, guia, peso_kg) "
                    "VALUES (%s, %s, %s, %s, %s) "
                    "ON CONFLICT (zona_id, guia) DO NOTHING RETURNING paquete_id",
                    (fila.zona_id, fila.colonia_id, manifiesto_id, fila.guia, fila.peso_kg or None),
                ).fetchone()
                if nuevo is None:
                    ya_registradas.append(fila.guia)
                    continue
                conexion.execute(
                    "INSERT INTO destinatario (zona_id, paquete_id, nombre, telefono, "
                    "calle_numero, referencias) VALUES (%s, %s, %s, %s, %s, %s)",
                    (
                        fila.zona_id,
                        nuevo[0],
                        fila.destinatario,
                        fila.telefono or None,
                        fila.calle_numero,
                        fila.referencias or None,
                    ),
                )
                guardados += 1
            if guardados == 0:
                # Al salir del with con un error, psycopg deshace la transacción completa.
                raise ManifiestoSinPaquetesNuevosError(ya_registradas)
        return ManifiestoGuardado(manifiesto_id, guardados, ya_registradas)
