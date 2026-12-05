"""Punto de entrada de la API REST de Zonalia."""

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from zonalia.api import (
    auth,
    demo,
    entregas,
    manifiestos,
    mapa,
    monitoreo,
    paquetes,
    reportes,
    usuarios,
)
from zonalia.api.bitacora_accesos import BitacoraAccesos, configurar_bitacora
from zonalia.api.config import obtener_config
from zonalia.api.documentacion import DESCRIPCION, GRUPOS

app = FastAPI(
    title="Zonalia API",
    version="1.0.0",
    description=DESCRIPCION,
    openapi_tags=GRUPOS,
)

# Solo la web publicada puede llamar a la API desde un navegador.
app.add_middleware(
    CORSMiddleware,
    allow_origins=obtener_config().cors_origenes,
    allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE"],
    allow_headers=["Authorization", "Content-Type"],
)

# Bitácora de accesos de la API (#16).
configurar_bitacora()
app.add_middleware(BitacoraAccesos)

app.include_router(auth.router)
app.include_router(paquetes.router)
app.include_router(usuarios.router)
app.include_router(entregas.router)
app.include_router(monitoreo.router)
app.include_router(manifiestos.router)
app.include_router(reportes.router)
app.include_router(mapa.router)
# Botones de la demostración de fallas (#140): responden 404 si DEMO_FALLAS no está activado.
app.include_router(demo.router)


@app.get("/health", tags=["salud"])
def health() -> dict[str, str]:
    """Indica que la API está viva. Lo usan Docker y el monitoreo de nodos."""
    return {"estado": "ok"}
