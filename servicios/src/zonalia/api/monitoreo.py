"""GET /monitoreo (#32): estado de los 4 nodos, solo para el administrador."""

from datetime import datetime
from typing import Annotated, Any

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, ConfigDict
from pymongo.errors import PyMongoError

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


@router.get("/monitoreo")
def ver_monitoreo(
    _: Annotated[UsuarioActual, Depends(requiere_rol("admin"))],
    repositorio: Annotated[RepositorioMonitoreo, Depends(obtener_repositorio_monitoreo)],
) -> list[EstadoNodo]:
    try:
        ultimas: dict[str, dict[str, Any]] = repositorio.ultimas()
    except PyMongoError as error:
        raise HTTPException(
            status.HTTP_503_SERVICE_UNAVAILABLE, "MongoDB (N4) no responde"
        ) from error
    return [EstadoNodo(**renglon) for renglon in resumir(ultimas)]
