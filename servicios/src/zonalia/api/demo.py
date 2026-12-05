"""Demostración de fallas (#140): botones del admin para tirar nodos en la presentación.

Apagado por omisión: si DEMO_FALLAS no vale "activado", estas rutas responden 404 como si
no existieran. Encendido, solo el administrador las usa y cada orden queda en la bitácora
de accesos. La API no toca Docker: le manda la orden firmada (zonalia.demo.firma) al agente
de la máquina del nodo, que solo sabe hacer 4 acciones fijas sobre su propio contenedor.
"""

import json
import os
import urllib.error
import urllib.request
from typing import Annotated, Literal

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel

from zonalia.api.bitacora_accesos import bitacora
from zonalia.api.documentacion import errores
from zonalia.api.seguridad import UsuarioActual, requiere_rol
from zonalia.demo.firma import firmar

router = APIRouter(prefix="/demo", tags=["demostración"])

Nodo = Literal["N2", "N3", "N4"]
Accion = Literal["detener", "arrancar", "pausar", "reanudar"]

# Qué se puede hacer con cada nodo y qué se espera ver (ADR-002 y ADR-004).
# N2 solo se detiene: volver a arrancarlo después de que N3 se promovió dejaría dos
# primarios; se reincorpora como réplica a mano (docs/bd/prueba-falla.md).
# N1 no tiene botón: es el servidor de esta misma API.
ESCENARIOS: dict[str, dict[str, object]] = {
    "N3": {
        "titulo": "Partición entre N2 y N3",
        "acciones": ["pausar", "reanudar"],
        "efecto": "Con N3 pausado, N2 no confirma escrituras (réplica síncrona, CP): la "
        "app no puede confirmar entregas hasta reanudar N3. No se pierde nada.",
    },
    "N4": {
        "titulo": "Caída de N4 (analítica)",
        "acciones": ["detener", "arrancar"],
        "efecto": "Reportes y monitoreo quedan sin datos; las entregas siguen funcionando.",
    },
    "N2": {
        "titulo": "Caída de N2 (base primaria)",
        "acciones": ["detener"],
        "efecto": "En unos 15 segundos el vigilante de N1 promueve N3 a primario y la app "
        "sigue funcionando. Regresar N2 como réplica es manual.",
    },
}


class EstadoEscenario(BaseModel):
    nodo: str
    titulo: str
    acciones: list[str]
    efecto: str
    estado: str


class ResultadoAccion(BaseModel):
    nodo: str
    accion: str
    estado: str


class ClienteAgentes:
    """Habla con el agente de cada máquina (DEMO_AGENTE_N2, _N3 y _N4 en el .env)."""

    def __init__(self, llave: str, direcciones: dict[str, str]) -> None:
        self.llave = llave
        self.direcciones = direcciones

    def _pedir(self, nodo: str, metodo: str, ruta: str, orden: str) -> str:
        base = self.direcciones.get(nodo, "")
        if not base.startswith(("http://", "https://")):
            raise ConnectionError(f"Sin agente configurado para {nodo}")
        hora, firma = firmar(self.llave, orden)
        peticion = urllib.request.Request(  # noqa: S310 (solo http/https, revisado arriba)
            base.rstrip("/") + ruta,
            method=metodo,
            headers={"X-Demo-Hora": hora, "X-Demo-Firma": firma},
        )
        try:
            with urllib.request.urlopen(peticion, timeout=25) as respuesta:  # nosec B310
                return str(json.loads(respuesta.read())["estado"])
        except (urllib.error.URLError, TimeoutError, KeyError, ValueError) as error:
            raise ConnectionError(f"El agente de {nodo} no respondió") from error

    def estado(self, nodo: str) -> str:
        return self._pedir(nodo, "GET", "/estado", "estado")

    def ordenar(self, nodo: str, accion: str) -> str:
        return self._pedir(nodo, "POST", f"/accion/{accion}", accion)


def demo_activa() -> None:
    """Sin DEMO_FALLAS=activado, la ruta no existe (404)."""
    if os.environ.get("DEMO_FALLAS") != "activado":
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Not Found")


def obtener_agentes() -> ClienteAgentes:
    return ClienteAgentes(
        os.environ.get("DEMO_LLAVE", ""),
        {nodo: os.environ.get(f"DEMO_AGENTE_{nodo}", "") for nodo in ESCENARIOS},
    )


Admin = Annotated[UsuarioActual, Depends(requiere_rol("admin"))]
Agentes = Annotated[ClienteAgentes, Depends(obtener_agentes)]


@router.get(
    "/nodos",
    dependencies=[Depends(demo_activa)],
    responses=errores(401, 403, 404),
)
def ver_escenarios(_: Admin, agentes: Agentes) -> list[EstadoEscenario]:
    """Los 3 escenarios de la demostración y el estado actual de cada contenedor
    (running, paused, exited o sin_respuesta). Solo admin y solo con DEMO_FALLAS=activado."""
    resultado = []
    for nodo, datos in ESCENARIOS.items():
        try:
            estado = agentes.estado(nodo)
        except ConnectionError:
            estado = "sin_respuesta"
        resultado.append(EstadoEscenario(nodo=nodo, estado=estado, **datos))  # type: ignore[arg-type]
    return resultado


@router.post(
    "/nodos/{nodo}/{accion}",
    dependencies=[Depends(demo_activa)],
    responses=errores(401, 403, 404, 409, 422, 502),
)
def ejecutar(nodo: Nodo, accion: Accion, usuario: Admin, agentes: Agentes) -> ResultadoAccion:
    """Aplica una acción a un nodo (por ejemplo, pausar N3 para simular la partición).
    Solo las acciones de su escenario; cada orden queda en la bitácora de accesos."""
    permitidas = ESCENARIOS[nodo]["acciones"]
    if accion not in permitidas:  # type: ignore[operator]
        raise HTTPException(status.HTTP_409_CONFLICT, f"{nodo} no admite la acción {accion}")
    registro: dict[str, object] = {
        "evento": "demo_falla",
        "usuario": usuario.nombre_usuario,
        "nodo": nodo,
        "accion": accion,
    }
    try:
        estado = agentes.ordenar(nodo, accion)
    except ConnectionError as error:
        bitacora.info(json.dumps({**registro, "resultado": "sin_respuesta"}))
        raise HTTPException(status.HTTP_502_BAD_GATEWAY, str(error)) from error
    bitacora.info(json.dumps({**registro, "resultado": estado}))
    return ResultadoAccion(nodo=nodo, accion=accion, estado=estado)
