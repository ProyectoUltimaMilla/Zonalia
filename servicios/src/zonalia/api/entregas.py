"""Ruta del repartidor y confirmación de entregas con foto, ubicación y firma (#27)."""

import os
from decimal import Decimal
from pathlib import Path
from typing import Annotated, Literal
from uuid import UUID

import psycopg
from fastapi import APIRouter, Depends, File, Form, HTTPException, Response, UploadFile, status
from pydantic import BaseModel

from zonalia.api import firma
from zonalia.api.documentacion import errores
from zonalia.api.fechas import hoy
from zonalia.api.seguridad import UsuarioActual, requiere_rol
from zonalia.datos.entregas import (
    EntregaGuardada,
    NuevaEntrega,
    ParadaRuta,
    RepositorioEntregas,
)
from zonalia.datos.eventos import RegistroEventos, RegistroEventosMongo, uri_mongo
from zonalia.datos.usuarios import conninfo_desde_entorno
from zonalia.dominio.errores import PaqueteAjenoError, TransicionInvalidaError

router = APIRouter(tags=["entregas"])

TAMANO_MAXIMO_FOTO = 5 * 1024 * 1024  # 5 MB
# Los primeros bytes de un JPEG y de un PNG. Así no basta con cambiarle el nombre a un archivo.
FIRMAS_DE_IMAGEN = {b"\xff\xd8\xff": ".jpg", b"\x89PNG\r\n\x1a\n": ".png"}


def obtener_repositorio_entregas() -> RepositorioEntregas:
    return RepositorioEntregas(lambda: psycopg.connect(conninfo_desde_entorno()))


def obtener_registro_eventos() -> RegistroEventos:
    return RegistroEventosMongo(uri_mongo())


def carpeta_evidencias() -> Path:
    return Path(os.environ.get("EVIDENCIAS_RUTA", "evidencias"))


Repartidor = Annotated[UsuarioActual, Depends(requiere_rol("repartidor"))]
Repositorio = Annotated[RepositorioEntregas, Depends(obtener_repositorio_entregas)]


class RespuestaEntrega(BaseModel):
    entrega_id: int
    paquete_id: int
    resultado: str
    repetida: bool
    foto_sha256: str | None
    evento_registrado: bool


@router.get("/mi-ruta", responses=errores(401, 403))
def mi_ruta(usuario: Repartidor, repositorio: Repositorio) -> list[ParadaRuta]:
    """Las entregas de hoy del repartidor que inició sesión, en el orden de la ruta."""
    return repositorio.mi_ruta(usuario.usuario_id, hoy())


@router.post("/mi-ruta/iniciar", responses=errores(401, 403))
def iniciar_ruta(usuario: Repartidor, repositorio: Repositorio) -> dict[str, int]:
    """El repartidor sale del centro: sus paquetes pasan de asignado a en_ruta."""
    return {"paquetes_en_ruta": repositorio.iniciar_ruta(usuario.usuario_id, hoy())}


def leer_foto(foto: UploadFile) -> tuple[bytes, str]:
    contenido = foto.file.read(TAMANO_MAXIMO_FOTO + 1)
    if len(contenido) > TAMANO_MAXIMO_FOTO:
        raise HTTPException(status.HTTP_413_REQUEST_ENTITY_TOO_LARGE, "La foto pasa de 5 MB")
    for inicio, extension in FIRMAS_DE_IMAGEN.items():
        if contenido.startswith(inicio):
            return contenido, extension
    raise HTTPException(status.HTTP_415_UNSUPPORTED_MEDIA_TYPE, "La foto debe ser JPG o PNG")


@router.post(
    "/entregas",
    status_code=status.HTTP_201_CREATED,
    responses=errores(401, 403, 409, 413, 415, 422),
)
def confirmar_entrega(
    usuario: Repartidor,
    repositorio: Repositorio,
    eventos: Annotated[RegistroEventos, Depends(obtener_registro_eventos)],
    respuesta: Response,
    zona_id: Annotated[int, Form(ge=1)],
    paquete_id: Annotated[int, Form(ge=1)],
    resultado: Annotated[Literal["entregado", "fallido"], Form()],
    clave_idempotencia: Annotated[UUID, Form()],
    motivo_fallo: Annotated[str | None, Form(max_length=200)] = None,
    latitud: Annotated[Decimal | None, Form(ge=-90, le=90)] = None,
    longitud: Annotated[Decimal | None, Form(ge=-180, le=180)] = None,
    foto: Annotated[UploadFile | None, File()] = None,
) -> RespuestaEntrega:
    """Confirma una entrega. Si es entregado, la foto es obligatoria y se firma su huella."""
    if resultado == "entregado" and foto is None:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, "Falta la foto de evidencia")
    if resultado == "fallido" and not (motivo_fallo or "").strip():
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, "Falta el motivo del fallo")

    huella = firma_b64 = ruta_foto = None
    if foto is not None:
        contenido, extension = leer_foto(foto)
        huella = firma.huella(contenido)
        firma_b64 = firma.firmar(firma.llave_privada(), huella)
        carpeta = carpeta_evidencias()
        carpeta.mkdir(parents=True, exist_ok=True)
        archivo = carpeta / f"{huella}{extension}"  # el nombre es la huella: nunca choca
        archivo.write_bytes(contenido)
        ruta_foto = archivo.name

    nueva = NuevaEntrega(
        zona_id,
        paquete_id,
        resultado,
        (motivo_fallo or None) if resultado == "fallido" else None,
        latitud,
        longitud,
        clave_idempotencia,
        ruta_foto,
        huella,
        firma_b64,
    )
    try:
        guardada, repetida = repositorio.registrar(nueva, usuario.usuario_id, hoy())
    except PaqueteAjenoError as error:
        raise HTTPException(status.HTTP_403_FORBIDDEN, str(error)) from error
    except TransicionInvalidaError as error:
        raise HTTPException(status.HTTP_409_CONFLICT, str(error)) from error

    registrado = False
    if repetida:
        respuesta.status_code = status.HTTP_200_OK
    else:
        registrado = eventos.registrar(
            {
                "tipo": "entrega",
                "entrega_id": guardada.entrega_id,
                "zona_id": zona_id,
                "paquete_id": paquete_id,
                "resultado": resultado,
                "motivo": nueva.motivo_fallo,
                "repartidor_id": usuario.usuario_id,
                "ubicacion": (
                    {"type": "Point", "coordinates": [float(longitud), float(latitud)]}
                    if latitud is not None and longitud is not None
                    else None
                ),
            }
        )
    return RespuestaEntrega(
        entrega_id=guardada.entrega_id,
        paquete_id=guardada.paquete_id,
        resultado=guardada.resultado,
        repetida=repetida,
        foto_sha256=guardada.foto_sha256,
        evento_registrado=registrado,
    )


@router.get("/entregas/{entrega_id}/verificacion", responses=errores(401, 403, 404))
def verificar_entrega(
    entrega_id: int,
    _: Annotated[UsuarioActual, Depends(requiere_rol("admin", "supervisor"))],
    repositorio: Repositorio,
) -> dict[str, bool | str | None]:
    """Recalcula la huella de la foto guardada y comprueba la firma Ed25519."""
    entrega: EntregaGuardada | None = repositorio.obtener(entrega_id)
    if entrega is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "La entrega no existe")
    if not entrega.foto_sha256 or not entrega.firma_ed25519:
        return {"tiene_foto": False, "foto_integra": None, "firma_valida": None}
    publica = firma.llave_privada().public_key()
    firma_valida = firma.verificar(publica, entrega.foto_sha256, entrega.firma_ed25519)
    if not entrega.foto_ruta:
        # La limpieza (#104) ya borró la foto: la huella y su firma siguen comprobándose.
        return {"tiene_foto": False, "foto_integra": None, "firma_valida": firma_valida}
    archivo = carpeta_evidencias() / entrega.foto_ruta
    huella_actual = firma.huella(archivo.read_bytes()) if archivo.exists() else ""
    return {
        "tiene_foto": True,
        "foto_integra": huella_actual == entrega.foto_sha256,
        "firma_valida": firma_valida,
    }
