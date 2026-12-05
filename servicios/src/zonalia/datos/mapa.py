"""Puntos del mapa de entregas (#54): dónde se confirmó cada entrega.

Solo salen las entregas que traen ubicación (la del GPS al confirmar). No sale ningún dato
personal del destinatario: ni nombre, ni teléfono, ni dirección, solo la guía, la zona,
el resultado y las coordenadas. A los 30 días la limpieza (#104) redondea las coordenadas
a 2 decimales, así que un punto viejo ya no señala una casa.
"""

from collections.abc import Callable
from dataclasses import dataclass
from datetime import date, datetime
from decimal import Decimal
from typing import Any

# Tope de puntos por consulta: un día normal son unos 700 paquetes.
MAXIMO_PUNTOS = 2000


@dataclass(frozen=True)
class PuntoEntrega:
    guia: str
    zona_id: int
    zona: str
    resultado: str
    latitud: Decimal
    longitud: Decimal
    registrada_en: datetime


_SELECT_PUNTOS = (
    "SELECT p.guia, p.zona_id, z.nombre, e.resultado, e.latitud, e.longitud, e.registrada_en "
    "FROM entrega e "
    "JOIN asignacion a ON a.asignacion_id = e.asignacion_id "
    "JOIN ruta r ON r.ruta_id = a.ruta_id "
    "JOIN paquete p ON p.zona_id = a.zona_id AND p.paquete_id = a.paquete_id "
    "JOIN zona z ON z.zona_id = p.zona_id "
    "WHERE r.fecha = %s AND e.latitud IS NOT NULL AND e.longitud IS NOT NULL "
)


class RepositorioMapa:
    def __init__(self, conectar: Callable[[], Any]) -> None:
        self._conectar = conectar

    def puntos(
        self, fecha: date, zona_id: int | None = None, repartidor_id: int | None = None
    ) -> list[PuntoEntrega]:
        """Entregas con ubicación de un día. Con repartidor_id, solo las de ese repartidor."""
        consulta = _SELECT_PUNTOS
        parametros: list[Any] = [fecha]
        if zona_id is not None:
            consulta += "AND p.zona_id = %s "
            parametros.append(zona_id)
        if repartidor_id is not None:
            consulta += "AND r.repartidor_id = %s "
            parametros.append(repartidor_id)
        consulta += "ORDER BY e.registrada_en LIMIT %s"
        parametros.append(MAXIMO_PUNTOS)
        with self._conectar() as conexion:
            filas = conexion.execute(consulta, tuple(parametros)).fetchall()
        return [PuntoEntrega(*fila) for fila in filas]
