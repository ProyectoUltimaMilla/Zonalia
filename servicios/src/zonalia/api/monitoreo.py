"""GET /monitoreo (#32): estado de los 4 nodos, solo para el administrador."""

from datetime import datetime
from typing import Annotated, Any

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, ConfigDict
from pymongo.errors import PyMongoError

from zonalia.api.documentacion import errores
from zonalia.api.seguridad import UsuarioActual, requiere_rol
from zonalia.datos.eventos import uri_mongo
from zonalia.datos.monitoreo import RepositorioMonitoreo, resumir

router = APIRouter(tags=["monitoreo"])


def obtener_repositorio_monitoreo() -> RepositorioMonitoreo:
    return RepositorioMonitoreo(uri_mongo())


class EstadoNodo(BaseModel):
    model_config = ConfigDict(extra="allow")  # cada servicio trae sus propias métricas

    nodo: str
    estado: str
    medido_en: datetime | None


@router.get("/monitoreo", responses=errores(401, 403, 503))
def ver_monitoreo(
    _: Annotated[UsuarioActual, Depends(requiere_rol("admin"))],
    repositorio: Annotated[RepositorioMonitoreo, Depends(obtener_repositorio_monitoreo)],
) -> list[EstadoNodo]:
    """Los 4 nodos con su estado (arriba, caido o sin_datos) y sus métricas. Solo admin."""
    try:
        ultimas: dict[str, dict[str, Any]] = repositorio.ultimas()
    except PyMongoError as error:
        raise HTTPException(
            status.HTTP_503_SERVICE_UNAVAILABLE, "MongoDB (N4) no responde"
        ) from error
    return [EstadoNodo(**renglon) for renglon in resumir(ultimas)]
