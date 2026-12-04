"""Mapa de entregas (#54): dónde se entregó cada paquete, sin trazar rutas.

El administrador y el supervisor ven todas las entregas del día (y pueden filtrar por zona);
el repartidor solo las suyas. Las coordenadas son las del GPS al confirmar la entrega (#27).
"""

from datetime import date
from typing import Annotated

import psycopg
from fastapi import APIRouter, Depends, Query

from zonalia.api.documentacion import errores
from zonalia.api.fechas import hoy
from zonalia.api.seguridad import UsuarioActual, requiere_rol
from zonalia.datos.mapa import PuntoEntrega, RepositorioMapa
from zonalia.datos.usuarios import conninfo_desde_entorno

router = APIRouter(tags=["mapa"])


def obtener_repositorio_mapa() -> RepositorioMapa:
    return RepositorioMapa(lambda: psycopg.connect(conninfo_desde_entorno()))


Usuario = Annotated[UsuarioActual, Depends(requiere_rol("admin", "supervisor", "repartidor"))]
Repositorio = Annotated[RepositorioMapa, Depends(obtener_repositorio_mapa)]


@router.get("/mapa/entregas", responses=errores(401, 403, 422))
def entregas_en_mapa(
    usuario: Usuario,
    repositorio: Repositorio,
    fecha: Annotated[date | None, Query(description="Día de la ruta; por omisión, hoy")] = None,
    zona_id: Annotated[int | None, Query(ge=1, le=5, description="Solo una zona")] = None,
) -> list[PuntoEntrega]:
    """Puntos donde se confirmaron las entregas del día, sin datos del destinatario."""
    solo_suyas = usuario.usuario_id if usuario.rol == "repartidor" else None
    return repositorio.puntos(fecha or hoy(), zona_id, solo_suyas)
