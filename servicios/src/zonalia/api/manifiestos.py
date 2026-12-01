"""POST /manifiestos (#30): el supervisor sube el manifiesto del día en CSV o JSON.

Usa los importadores del #22 para limpiar y clasificar por zona, y guarda lo aceptado.
Responde cuántos se guardaron y la lista de rechazados con su motivo, para corregirlos.
"""

import tempfile
from pathlib import Path
from typing import Annotated, Any

import psycopg
from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile, status

from zonalia.api.documentacion import errores
from zonalia.api.seguridad import UsuarioActual, requiere_rol
from zonalia.datos.importadores import ManifiestoInvalidoError, importador_para
from zonalia.datos.manifiestos import (
    ManifiestoRepetidoError,
    ManifiestoSinPaquetesNuevosError,
    RepositorioManifiestos,
)
from zonalia.datos.usuarios import conninfo_desde_entorno
from zonalia.dominio.clasificador import Clasificador

router = APIRouter(tags=["manifiestos"])

TAMANO_MAXIMO = 2 * 1024 * 1024  # unas 10 000 filas; el día normal trae unas 700
EXTENSIONES = {".csv", ".json"}


def obtener_repositorio_manifiestos() -> RepositorioManifiestos:
    conninfo = conninfo_desde_entorno()
    return RepositorioManifiestos(lambda: psycopg.connect(conninfo))


@router.post(
    "/manifiestos",
    status_code=status.HTTP_201_CREATED,
    responses=errores(401, 403, 409, 413, 415, 422),
)
def importar_manifiesto(
    usuario: Annotated[UsuarioActual, Depends(requiere_rol("supervisor", "admin"))],
    repositorio: Annotated[RepositorioManifiestos, Depends(obtener_repositorio_manifiestos)],
    archivo: Annotated[UploadFile, File()],
    paqueteria_id: Annotated[int, Form(ge=1)] = 1,
) -> dict[str, Any]:
    """Importa un manifiesto .csv o .json (hasta 2 MB) y regresa guardados y rechazados."""
    nombre = Path(archivo.filename or "").name  # sin carpetas: nunca se usa como ruta
    extension = Path(nombre).suffix.lower()
    if extension not in EXTENSIONES:
        raise HTTPException(status.HTTP_415_UNSUPPORTED_MEDIA_TYPE, "Sube un archivo .csv o .json")
    contenido = archivo.file.read(TAMANO_MAXIMO + 1)
    if len(contenido) > TAMANO_MAXIMO:
        raise HTTPException(status.HTTP_413_REQUEST_ENTITY_TOO_LARGE, "El archivo pasa de 2 MB")

    clasificador = Clasificador(repositorio.catalogo())
    # Los importadores leen de un archivo; se usa uno temporal que se borra al terminar.
    with tempfile.TemporaryDirectory() as carpeta:
        ruta = Path(carpeta) / f"manifiesto{extension}"
        ruta.write_bytes(contenido)
        try:
            resultado = importador_para(ruta, clasificador).importar(ruta)
        except ManifiestoInvalidoError as error:
            raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, str(error)) from error

    rechazados = resultado.rechazados.to_dict(orient="records")
    if resultado.aceptados.empty:
        raise HTTPException(
            status.HTTP_422_UNPROCESSABLE_ENTITY,
            {"mensaje": "Ninguna fila se pudo importar", "rechazados": rechazados},
        )
    try:
        guardado = repositorio.guardar(
            resultado.aceptados, paqueteria_id, nombre, usuario.usuario_id
        )
    except ManifiestoRepetidoError as error:
        raise HTTPException(status.HTTP_409_CONFLICT, str(error)) from error
    except ManifiestoSinPaquetesNuevosError as error:
        raise HTTPException(
            status.HTTP_409_CONFLICT,
            {
                "mensaje": str(error),
                "rechazados": rechazados
                + [
                    {"guia": g, "motivo": "La guía ya estaba registrada"}
                    for g in error.ya_registradas
                ],
            },
        ) from error
    except psycopg.errors.ForeignKeyViolation as error:
        raise HTTPException(
            status.HTTP_422_UNPROCESSABLE_ENTITY, "La paquetería no existe"
        ) from error

    rechazados += [
        {"guia": guia, "motivo": "La guía ya estaba registrada"} for guia in guardado.ya_registradas
    ]
    return {
        "manifiesto_id": guardado.manifiesto_id,
        "guardados": guardado.guardados,
        "duplicados_en_archivo": resultado.duplicados,
        "rechazados": rechazados,
    }
