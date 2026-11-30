"""Medición de los 4 nodos (#32). Cada función regresa un diccionario listo para MongoDB.

Si un nodo no responde, la medición dice arriba=False y el motivo; nunca lanza error,
porque el monitoreo tiene que seguir midiendo a los demás.
"""

import os
import ssl
import time
import urllib.request
from collections.abc import Callable
from datetime import UTC, datetime
from typing import Any

import psycopg
from pymongo import MongoClient
from pymongo.errors import PyMongoError

Medicion = dict[str, Any]

# Una sola consulta por nodo de PostgreSQL. Funciona igual en el primario y en la réplica:
#   retraso_replica_s en el primario: el mayor replay_lag de sus réplicas (NULL si no tiene);
#   en la réplica: cuánto hace que aplicó la última transacción que le llegó.
SQL_POSTGRES = """
SELECT pg_is_in_recovery(),
       (SELECT count(*) FROM pg_stat_activity WHERE datname = current_database()),
       pg_database_size(current_database()),
       CASE WHEN pg_is_in_recovery()
            THEN extract(epoch FROM now() - pg_last_xact_replay_timestamp())
            ELSE (SELECT extract(epoch FROM max(replay_lag)) FROM pg_stat_replication)
       END
"""


def _base(nodo: str, servicio: str) -> Medicion:
    return {"nodo": nodo, "servicio": servicio, "medido_en": datetime.now(UTC)}


def conninfo_monitor(host: str) -> str:
    return psycopg.conninfo.make_conninfo(
        host=host,
        dbname=os.environ.get("POSTGRES_DB", "zonalia"),
        user=os.environ.get("MONITOR_USER", ""),
        password=os.environ.get("MONITOR_PASSWORD", ""),
        connect_timeout=int(os.environ.get("MONITOREO_TIMEOUT", "3")),
        sslmode=os.environ.get("POSTGRES_SSLMODE", "prefer"),
        sslrootcert=os.environ.get("POSTGRES_SSLROOTCERT") or None,
    )


def medir_postgres(
    nodo: str, host: str, conectar: Callable[[str], Any] = psycopg.connect
) -> Medicion:
    medicion = _base(nodo, "postgresql")
    try:
        with conectar(conninfo_monitor(host)) as conexion:
            replica, conexiones, tamano, retraso = conexion.execute(SQL_POSTGRES).fetchone()
    except psycopg.Error as error:
        return medicion | {"arriba": False, "motivo": type(error).__name__}
    return medicion | {
        "arriba": True,
        "rol": "replica" if replica else "primario",
        "conexiones": int(conexiones),
        "tamano_mb": round(tamano / 1024 / 1024, 1),
        "retraso_replica_s": None if retraso is None else round(float(retraso), 2),
    }


def medir_mongo(nodo: str, cliente: MongoClient) -> Medicion:
    medicion = _base(nodo, "mongodb")
    try:
        estado = cliente.admin.command("serverStatus")
        datos = cliente["zonalia"].command("dbStats")
    except PyMongoError as error:
        return medicion | {"arriba": False, "motivo": type(error).__name__}
    return medicion | {
        "arriba": True,
        "conexiones": int(estado["connections"]["current"]),
        "tamano_mb": round(datos.get("dataSize", 0) / 1024 / 1024, 1),
    }


def medir_api(nodo: str, url: str, abrir: Callable[..., Any] = urllib.request.urlopen) -> Medicion:
    """N1: la API detrás de Nginx. Mide cuánto tarda /health por HTTPS."""
    medicion = _base(nodo, "api")
    ca = os.environ.get("POSTGRES_SSLROOTCERT") or None
    contexto = ssl.create_default_context(cafile=ca)
    inicio = time.perf_counter()
    try:
        with abrir(f"{url}/health", timeout=3, context=contexto) as respuesta:
            codigo = respuesta.status
    except OSError as error:  # URLError, timeout y errores de TLS heredan de OSError
        return medicion | {"arriba": False, "motivo": type(error).__name__}
    return medicion | {
        "arriba": codigo == 200,
        "respuesta_ms": round((time.perf_counter() - inicio) * 1000, 1),
    }
