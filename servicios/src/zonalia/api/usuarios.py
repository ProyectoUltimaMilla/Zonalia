"""Gestión de usuarios y repartidores (#28). Solo el administrador da de alta y cambia;
el supervisor solo consulta repartidores para asignar."""

from datetime import date
from typing import Annotated, Literal

import psycopg
from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, ConfigDict, Field, model_validator

from zonalia.api.documentacion import errores
from zonalia.api.fechas import hoy
from zonalia.api.seguridad import UsuarioActual, hashear_contrasena, requiere_rol
from zonalia.datos.gestion_usuarios import RepartidorConCarga, RepositorioGestionUsuarios, Usuario
from zonalia.datos.usuarios import conninfo_desde_entorno
from zonalia.dominio.errores import UsuarioDuplicadoError, UsuarioNoEncontradoError

router = APIRouter(tags=["usuarios"])

Rol = Literal["admin", "supervisor", "repartidor"]


def obtener_repositorio_gestion() -> RepositorioGestionUsuarios:
    return RepositorioGestionUsuarios(lambda: psycopg.connect(conninfo_desde_entorno()))


class NuevoUsuario(BaseModel):
    model_config = ConfigDict(
        json_schema_extra={
            "examples": [
                {
                    "nombre_usuario": "rep21",
                    "nombre_completo": "Laura Esparza",
                    "contrasena": "una-contrasena-larga",
                    "rol": "repartidor",
                    "zona_id": 3,
                    "capacidad_diaria": 60,
                }
            ]
        }
    )

    nombre_usuario: str = Field(pattern=r"^[a-z0-9_.]{3,30}$")
    nombre_completo: str = Field(min_length=3, max_length=120)
    contrasena: str = Field(min_length=10, max_length=128)
    rol: Rol
    zona_id: int | None = Field(default=None, ge=1)
    capacidad_diaria: int | None = Field(default=None, ge=1, le=200)

    @model_validator(mode="after")
    def repartidor_con_zona(self) -> "NuevoUsuario":
        if self.rol == "repartidor" and self.zona_id is None:
            raise ValueError("Un repartidor necesita zona_id")
        if self.rol == "repartidor" and self.capacidad_diaria is None:
            self.capacidad_diaria = 60
        return self


class CambiosUsuario(BaseModel):
    model_config = ConfigDict(json_schema_extra={"examples": [{"activo": False}]})

    nombre_completo: str | None = Field(default=None, min_length=3, max_length=120)
    activo: bool | None = None
    contrasena: str | None = Field(default=None, min_length=10, max_length=128)
    zona_id: int | None = Field(default=None, ge=1)
    capacidad_diaria: int | None = Field(default=None, ge=1, le=200)


SoloAdmin = Annotated[UsuarioActual, Depends(requiere_rol("admin"))]
Repositorio = Annotated[RepositorioGestionUsuarios, Depends(obtener_repositorio_gestion)]


@router.get("/usuarios", responses=errores(401, 403))
def listar_usuarios(_: SoloAdmin, repositorio: Repositorio) -> list[Usuario]:
    """Todos los usuarios, activos e inactivos, con su zona si son repartidores."""
    return repositorio.listar()


@router.post(
    "/usuarios", status_code=status.HTTP_201_CREATED, responses=errores(401, 403, 404, 409, 422)
)
def crear_usuario(datos: NuevoUsuario, _: SoloAdmin, repositorio: Repositorio) -> Usuario:
    """Da de alta un usuario. La contraseña se guarda solo como hash argon2."""
    try:
        return repositorio.crear(
            datos.nombre_usuario,
            datos.nombre_completo,
            hashear_contrasena(datos.contrasena),
            datos.rol,
            datos.zona_id,
            datos.capacidad_diaria,
        )
    except UsuarioDuplicadoError as error:
        raise HTTPException(status.HTTP_409_CONFLICT, str(error)) from error


@router.patch("/usuarios/{usuario_id}", responses=errores(401, 403, 404, 409, 422))
def cambiar_usuario(
    usuario_id: int, datos: CambiosUsuario, admin: SoloAdmin, repositorio: Repositorio
) -> Usuario:
    """Cambia datos o desactiva (activo=false). No hay DELETE: nunca se borra a nadie."""
    if usuario_id == admin.usuario_id and datos.activo is False:
        raise HTTPException(status.HTTP_409_CONFLICT, "No puedes desactivar tu propia cuenta")
    cambios = datos.model_dump(exclude_unset=True, exclude={"contrasena"})
    if datos.contrasena is not None:
        cambios["hash_contrasena"] = hashear_contrasena(datos.contrasena)
    try:
        return repositorio.actualizar(usuario_id, cambios)
    except UsuarioNoEncontradoError as error:
        raise HTTPException(status.HTTP_404_NOT_FOUND, str(error)) from error


@router.get("/repartidores", responses=errores(401, 403))
def listar_repartidores(
    _: Annotated[UsuarioActual, Depends(requiere_rol("admin", "supervisor"))],
    repositorio: Repositorio,
    zona_id: Annotated[int | None, Query(ge=1)] = None,
    fecha: date | None = None,
) -> list[RepartidorConCarga]:
    """Repartidores activos con cuántos paquetes llevan en el día (para asignar, #40)."""
    return repositorio.repartidores(zona_id, fecha or hoy())
