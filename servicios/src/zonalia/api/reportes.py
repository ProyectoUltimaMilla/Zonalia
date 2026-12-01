"""GET /reportes/{indicador} (#36): la gráfica del indicador en PNG.

Lee con la cuenta de análisis (solo lectura) y MongoDB. Cada gráfica se guarda 10 minutos
en memoria: calcularla lee unas 100 000 entregas y no hace falta repetirlo en cada clic.
"""

import time
from typing import Annotated, Literal

import psycopg
from fastapi import APIRouter, Depends, HTTPException, Response, status
from pymongo import MongoClient
from pymongo.errors import PyMongoError

from zonalia.analisis.conexion import conninfo_analisis
from zonalia.analisis.reportes import generar
from zonalia.api.documentacion import errores
from zonalia.api.seguridad import UsuarioActual, requiere_rol
from zonalia.datos.eventos import uri_mongo

router = APIRouter(tags=["reportes"])

Indicador = Literal[
    "paquetes-por-dia", "primer-intento", "minutos-por-entrega", "fallas-por-colonia"
]
SEGUNDOS_EN_MEMORIA = 600
_memoria: dict[str, tuple[float, bytes]] = {}


def calcular(indicador: str) -> bytes:
    base = MongoClient(uri_mongo(), serverSelectionTimeoutMS=3000)["zonalia"]
    conninfo = conninfo_analisis()
    return generar(indicador, base, lambda: psycopg.connect(conninfo))


def obtener_calculo():
    return calcular


@router.get(
    "/reportes/{indicador}",
    response_class=Response,
    responses={
        200: {"content": {"image/png": {}}, "description": "La gráfica en PNG"},
        **errores(401, 403, 422, 503),
    },
)
def ver_reporte(
    indicador: Indicador,
    _: Annotated[UsuarioActual, Depends(requiere_rol("admin", "supervisor"))],
    calculo: Annotated[object, Depends(obtener_calculo)],
) -> Response:
    """Una de las 4 gráficas del análisis de entregas, como imagen PNG."""
    guardado = _memoria.get(indicador)
    if guardado and time.monotonic() - guardado[0] < SEGUNDOS_EN_MEMORIA:
        png = guardado[1]
    else:
        try:
            png = calculo(indicador)
        except (PyMongoError, psycopg.OperationalError) as error:
            raise HTTPException(
                status.HTTP_503_SERVICE_UNAVAILABLE, "La base analítica no responde"
            ) from error
        _memoria[indicador] = (time.monotonic(), png)
    return Response(png, media_type="image/png", headers={"Cache-Control": "private, max-age=600"})
