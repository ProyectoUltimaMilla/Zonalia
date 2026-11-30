"""Lectura de los datos del análisis (#36): PostgreSQL (cuenta de análisis) y MongoDB (#29)."""

from typing import Any

import pandas as pd
from pymongo.database import Database

SQL_PAQUETES_POR_DIA = """
SELECT (p.recibido_en AT TIME ZONE 'America/Mexico_City')::date AS fecha, z.nombre AS zona,
       count(*) AS paquetes
FROM paquete p JOIN zona z ON z.zona_id = p.zona_id
GROUP BY 1, 2
"""
SQL_ZONAS = "SELECT zona_id, nombre FROM zona"
SQL_COLONIAS = """
SELECT c.colonia_id, c.nombre || ' (' || c.codigo_postal || ')' AS colonia, z.nombre AS zona
FROM colonia c JOIN zona z ON z.zona_id = c.zona_id
"""
# La cuenta de análisis solo puede leer estas columnas de usuario (#33): nunca el hash.
SQL_REPARTIDORES = "SELECT usuario_id, nombre_usuario FROM usuario WHERE rol = 'repartidor'"


def tabla(conexion: Any, consulta: str) -> pd.DataFrame:
    cursor = conexion.execute(consulta)
    columnas = [c.name for c in cursor.description]
    return pd.DataFrame(cursor.fetchall(), columns=columnas)


def paquetes(conexion: Any) -> pd.DataFrame:
    return tabla(conexion, SQL_PAQUETES_POR_DIA)


def entregas(base: Database, conexion: Any) -> pd.DataFrame:
    """Una fila por entrega, con el nombre de la zona y el usuario del repartidor."""
    documentos = base.eventos.find(
        {"tipo": "entrega"},
        {
            "_id": 0,
            "zona_id": 1,
            "paquete_id": 1,
            "resultado": 1,
            "repartidor_id": 1,
            "registrado_en": 1,
        },
    )
    datos = pd.DataFrame(list(documentos))
    if datos.empty:
        return pd.DataFrame(
            columns=["zona", "paquete_id", "resultado", "repartidor", "registrado_en"]
        )
    datos["registrado_en"] = pd.to_datetime(datos["registrado_en"], utc=True)
    zonas = tabla(conexion, SQL_ZONAS).set_index("zona_id")["nombre"]
    repartidores = tabla(conexion, SQL_REPARTIDORES).set_index("usuario_id")["nombre_usuario"]
    datos["zona"] = datos["zona_id"].map(zonas)
    datos["repartidor"] = datos["repartidor_id"].map(repartidores)
    return datos


def incidencias(base: Database) -> pd.DataFrame:
    documentos = base.incidencias.find({}, {"_id": 0, "colonia_id": 1, "motivo": 1})
    return pd.DataFrame(list(documentos), columns=["colonia_id", "motivo"])


def colonias(conexion: Any) -> pd.DataFrame:
    return tabla(conexion, SQL_COLONIAS)
