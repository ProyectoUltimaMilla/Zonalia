"""Ruta del día del repartidor y confirmación de entregas (#27).

Reglas que se cumplen aquí (y en la base, que es la última palabra):
- Un repartidor solo ve y confirma paquetes de SU ruta de hoy.
- La misma confirmación enviada dos veces (misma clave de idempotencia) se guarda una vez.
- El paquete pasa a entregado o fallido; el trigger del #11 rechaza un cambio no permitido.
- La base sabe quién hizo cada cambio (zonalia.usuario_id) para el historial del #11.
"""

from collections.abc import Callable
from dataclasses import dataclass
from datetime import date, datetime
from decimal import Decimal
from typing import Any
from uuid import UUID

import psycopg

from zonalia.datos.paquetes import traducir_error
from zonalia.dominio.errores import PaqueteAjenoError


@dataclass(frozen=True)
class ParadaRuta:
    orden: int
    zona_id: int
    paquete_id: int
    guia: str
    estado: str
    colonia: str
    codigo_postal: str
    destinatario: str
    telefono: str | None
    direccion: str
    referencias: str | None


@dataclass(frozen=True)
class NuevaEntrega:
    zona_id: int
    paquete_id: int
    resultado: str
    motivo_fallo: str | None
    latitud: Decimal | None
    longitud: Decimal | None
    clave_idempotencia: UUID
    foto_ruta: str | None
    foto_sha256: str | None
    firma_ed25519: str | None


@dataclass(frozen=True)
class EntregaGuardada:
    entrega_id: int
    zona_id: int
    paquete_id: int
    resultado: str
    registrada_en: datetime
    foto_ruta: str | None = None
    foto_sha256: str | None = None
    firma_ed25519: str | None = None


_SELECT_ENTREGA = (
    "SELECT e.entrega_id, a.zona_id, a.paquete_id, e.resultado, e.registrada_en, "
    "e.foto_ruta, e.foto_sha256, e.firma_ed25519 "
    "FROM entrega e JOIN asignacion a ON a.asignacion_id = e.asignacion_id "
)


def fijar_usuario(conexion: Any, usuario_id: int) -> None:
    """Le dice a la base quién hace el cambio; solo dura la transacción (SET LOCAL)."""
    conexion.execute("SELECT set_config('zonalia.usuario_id', %s, true)", (str(usuario_id),))


class RepositorioEntregas:
    def __init__(self, conectar: Callable[[], Any]) -> None:
        self._conectar = conectar

    def mi_ruta(self, repartidor_id: int, fecha: date) -> list[ParadaRuta]:
        """Paradas de hoy en orden. Teléfono y dirección se descifran solo aquí (#33)."""
        with self._conectar() as conexion:
            filas = conexion.execute(
                "SELECT a.orden, p.zona_id, p.paquete_id, p.guia, p.estado, c.nombre, "
                "c.codigo_postal, d.nombre, descifrar(d.telefono), descifrar(d.calle_numero), "
                "d.referencias "
                "FROM ruta r "
                "JOIN asignacion a ON a.ruta_id = r.ruta_id "
                "JOIN paquete p ON p.zona_id = a.zona_id AND p.paquete_id = a.paquete_id "
                "JOIN colonia c ON c.colonia_id = p.colonia_id "
                "JOIN destinatario d ON d.zona_id = p.zona_id AND d.paquete_id = p.paquete_id "
                "WHERE r.repartidor_id = %s AND r.fecha = %s "
                "ORDER BY a.orden",
                (repartidor_id, fecha),
            ).fetchall()
        return [ParadaRuta(*fila) for fila in filas]

    def iniciar_ruta(self, repartidor_id: int, fecha: date) -> int:
        """El repartidor sale: sus paquetes asignados pasan a en_ruta. Regresa cuántos."""
        with self._conectar() as conexion:
            fijar_usuario(conexion, repartidor_id)
            conexion.execute(
                "UPDATE ruta SET estado = 'en_curso' "
                "WHERE repartidor_id = %s AND fecha = %s AND estado = 'abierta'",
                (repartidor_id, fecha),
            )
            cursor = conexion.execute(
                "UPDATE paquete p SET estado = 'en_ruta' "
                "FROM asignacion a JOIN ruta r ON r.ruta_id = a.ruta_id "
                "WHERE p.zona_id = a.zona_id AND p.paquete_id = a.paquete_id "
                "AND r.repartidor_id = %s AND r.fecha = %s AND p.estado = 'asignado'",
                (repartidor_id, fecha),
            )
            return cursor.rowcount

    def registrar(
        self, entrega: NuevaEntrega, repartidor_id: int, fecha: date
    ) -> tuple[EntregaGuardada, bool]:
        """Guarda la entrega en una transacción. Regresa (entrega, True si ya existía)."""
        try:
            with self._conectar() as conexion:
                fijar_usuario(conexion, repartidor_id)
                previa = conexion.execute(
                    _SELECT_ENTREGA + "WHERE e.clave_idempotencia = %s",
                    (entrega.clave_idempotencia,),
                ).fetchone()
                if previa:
                    return EntregaGuardada(*previa), True
                fila = conexion.execute(
                    "SELECT a.asignacion_id FROM asignacion a "
                    "JOIN ruta r ON r.ruta_id = a.ruta_id "
                    "WHERE a.zona_id = %s AND a.paquete_id = %s "
                    "AND r.repartidor_id = %s AND r.fecha = %s "
                    "FOR UPDATE OF a",
                    (entrega.zona_id, entrega.paquete_id, repartidor_id, fecha),
                ).fetchone()
                if fila is None:
                    raise PaqueteAjenoError(
                        f"El paquete {entrega.paquete_id} no está en tu ruta de hoy"
                    )
                guardada = conexion.execute(
                    "INSERT INTO entrega (asignacion_id, resultado, motivo_fallo, latitud, "
                    "longitud, foto_ruta, foto_sha256, firma_ed25519, clave_idempotencia, "
                    "registrada_por) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s) "
                    "RETURNING entrega_id, registrada_en",
                    (
                        fila[0],
                        entrega.resultado,
                        entrega.motivo_fallo,
                        entrega.latitud,
                        entrega.longitud,
                        entrega.foto_ruta,
                        entrega.foto_sha256,
                        entrega.firma_ed25519,
                        entrega.clave_idempotencia,
                        repartidor_id,
                    ),
                ).fetchone()
                conexion.execute(
                    "UPDATE paquete SET estado = %s WHERE zona_id = %s AND paquete_id = %s",
                    (entrega.resultado, entrega.zona_id, entrega.paquete_id),
                )
        except psycopg.errors.UniqueViolation:
            # Otra petición con la misma clave ganó por milisegundos: se regresa esa.
            with self._conectar() as conexion:
                previa = conexion.execute(
                    _SELECT_ENTREGA + "WHERE e.clave_idempotencia = %s",
                    (entrega.clave_idempotencia,),
                ).fetchone()
            if previa is None:
                raise
            return EntregaGuardada(*previa), True
        except psycopg.Error as error:
            raise traducir_error(error) from error
        return (
            EntregaGuardada(
                guardada[0],
                entrega.zona_id,
                entrega.paquete_id,
                entrega.resultado,
                guardada[1],
                entrega.foto_ruta,
                entrega.foto_sha256,
                entrega.firma_ed25519,
            ),
            False,
        )

    def obtener(self, entrega_id: int) -> EntregaGuardada | None:
        with self._conectar() as conexion:
            fila = conexion.execute(
                _SELECT_ENTREGA + "WHERE e.entrega_id = %s", (entrega_id,)
            ).fetchone()
        return EntregaGuardada(*fila) if fila else None
