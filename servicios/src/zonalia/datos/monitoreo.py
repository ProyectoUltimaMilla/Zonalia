"""Lectura del monitoreo de nodos (#32) desde MongoDB, para GET /monitoreo."""

from datetime import UTC, datetime, timedelta
from typing import Any

from pymongo import MongoClient

NODOS = ("N1", "N2", "N3", "N4")

# El monitoreo mide cada minuto. Si la última medición de un nodo tiene más de 3 minutos,
# el que se cayó pudo ser el propio monitoreo o la red hacia él: el nodo sale como sin_datos.
VIGENCIA = timedelta(minutes=3)


def resumir(
    ultimas: dict[str, dict[str, Any]], ahora: datetime | None = None
) -> list[dict[str, Any]]:
    """Un renglón por nodo, siempre los 4, con su estado: arriba, caido o sin_datos."""
    ahora = ahora or datetime.now(UTC)
    renglones = []
    for nodo in NODOS:
        medicion = ultimas.get(nodo)
        if medicion is None:
            renglones.append({"nodo": nodo, "estado": "sin_datos", "medido_en": None})
            continue
        medido_en = medicion["medido_en"]
        if medido_en.tzinfo is None:  # pymongo regresa fechas sin zona; están en UTC
            medido_en = medido_en.replace(tzinfo=UTC)
        if ahora - medido_en > VIGENCIA:
            estado = "sin_datos"
        else:
            estado = "arriba" if medicion["arriba"] else "caido"
        detalle = {k: v for k, v in medicion.items() if k not in ("_id", "arriba", "medido_en")}
        renglones.append({"nodo": nodo, "estado": estado, "medido_en": medido_en, **detalle})
    return renglones


class RepositorioMonitoreo:
    def __init__(self, uri: str, base: str = "zonalia") -> None:
        self._cliente: MongoClient = MongoClient(uri, serverSelectionTimeoutMS=2000)
        self._coleccion = self._cliente[base]["monitoreo"]

    def ultimas(self) -> dict[str, dict[str, Any]]:
        """La medición más reciente de cada nodo (usa el índice nodo + medido_en)."""
        resultado = self._coleccion.aggregate(
            [
                {"$sort": {"nodo": 1, "medido_en": -1}},
                {"$group": {"_id": "$nodo", "ultima": {"$first": "$$ROOT"}}},
            ]
        )
        return {fila["_id"]: fila["ultima"] for fila in resultado}
