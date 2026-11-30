"""Eventos de entrega en MongoDB (#27). La base analítica (#29) los usa para reportes.

MongoDB es analítica: si no responde, la entrega ya quedó guardada en PostgreSQL y no se
pierde nada. Por eso un fallo aquí se anota en el log y no tumba la confirmación.
"""

import logging
import os
from datetime import UTC, datetime
from typing import Any, Protocol
from urllib.parse import quote_plus

from pymongo import MongoClient
from pymongo.errors import PyMongoError

bitacora = logging.getLogger("zonalia.eventos")


class RegistroEventos(Protocol):
    def registrar(self, evento: dict[str, Any]) -> bool: ...


def uri_mongo() -> str:
    usuario = os.environ.get("MONGO_USER", "")
    clave = os.environ.get("MONGO_PASSWORD", "")
    host = os.environ.get("MONGO_HOST", "localhost")
    credenciales = f"{quote_plus(usuario)}:{quote_plus(clave)}@" if usuario else ""
    return f"mongodb://{credenciales}{host}:27017/?authSource=admin"


class RegistroEventosMongo:
    def __init__(self, uri: str, base: str = "zonalia") -> None:
        self._cliente: MongoClient = MongoClient(uri, serverSelectionTimeoutMS=2000)
        self._coleccion = self._cliente[base]["eventos"]

    def registrar(self, evento: dict[str, Any]) -> bool:
        try:
            self._coleccion.insert_one({**evento, "registrado_en": datetime.now(UTC)})
        except PyMongoError as error:
            bitacora.warning("No se pudo guardar el evento en MongoDB: %s", error)
            return False
        return True
