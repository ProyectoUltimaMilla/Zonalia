"""Monitoreo de nodos (#32): corre en N4 y cada minuto guarda en MongoDB cómo está cada nodo.

Uso:  python -m zonalia.monitoreo            mide cada MONITOREO_SEGUNDOS (60)
      python -m zonalia.monitoreo --una-vez  una sola medición (para probar)
"""

import argparse
import logging
import os
import time

from pymongo import ASCENDING, DESCENDING, MongoClient

from zonalia.datos.eventos import uri_mongo
from zonalia.monitoreo.medicion import Medicion, medir_api, medir_mongo, medir_postgres

bitacora = logging.getLogger("zonalia.monitoreo")

DIAS_QUE_SE_GUARDAN = 7


def medir_todo(mongo: MongoClient) -> list[Medicion]:
    return [
        medir_api("N1", os.environ.get("MONITOREO_N1", "https://10.10.0.1")),
        medir_postgres("N2", os.environ.get("MONITOREO_N2", "10.10.0.2")),
        medir_postgres("N3", os.environ.get("MONITOREO_N3", "10.10.0.3")),
        medir_mongo("N4", mongo),
    ]


def preparar(coleccion) -> None:
    """Índice para leer la última medición de cada nodo y TTL para no llenar el disco."""
    coleccion.create_index([("nodo", ASCENDING), ("medido_en", DESCENDING)])
    coleccion.create_index("medido_en", expireAfterSeconds=DIAS_QUE_SE_GUARDAN * 86400)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--una-vez", action="store_true")
    argumentos = parser.parse_args()
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s")

    mongo: MongoClient = MongoClient(uri_mongo(), serverSelectionTimeoutMS=2000)
    coleccion = mongo["zonalia"]["monitoreo"]
    preparar(coleccion)
    segundos = int(os.environ.get("MONITOREO_SEGUNDOS", "60"))
    while True:
        mediciones = medir_todo(mongo)
        coleccion.insert_many(mediciones)
        bitacora.info(
            " ".join(f"{m['nodo']}={'arriba' if m['arriba'] else 'CAIDO'}" for m in mediciones)
        )
        if argumentos.una_vez:
            return
        time.sleep(segundos)


if __name__ == "__main__":
    main()
