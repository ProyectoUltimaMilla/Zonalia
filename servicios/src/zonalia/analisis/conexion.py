"""Conexión de solo lectura para el ETL (#29) y el análisis (#36).

Usa la cuenta de análisis (#33): lee todo menos los datos del destinatario y las
contraseñas, y no puede escribir. Prefiere la réplica (N3) para no cargar al primario;
si la réplica no responde, lee del primario.
"""

import os

import psycopg


def conninfo_analisis() -> str:
    hosts = ",".join(h.strip() for h in os.environ.get("POSTGRES_HOSTS", "localhost").split(","))
    return psycopg.conninfo.make_conninfo(
        host=hosts,
        target_session_attrs="prefer-standby",
        connect_timeout=int(os.environ.get("POSTGRES_TIMEOUT", "10")),
        dbname=os.environ.get("POSTGRES_DB", "zonalia"),
        user=os.environ.get("POSTGRES_ANALISIS_USER", ""),
        password=os.environ.get("POSTGRES_ANALISIS_PASSWORD", ""),
        sslmode=os.environ.get("POSTGRES_SSLMODE", "prefer"),
        sslrootcert=os.environ.get("POSTGRES_SSLROOTCERT") or None,
    )
