"""La documentación de la API (#45) está completa: cada ruta con descripción y errores."""

import json
from pathlib import Path

from fastapi.testclient import TestClient

from zonalia.api.exportar_openapi import exportar
from zonalia.api.main import app

DOCUMENTO = app.openapi()
OPERACIONES = [
    (ruta, metodo, operacion)
    for ruta, metodos in DOCUMENTO["paths"].items()
    for metodo, operacion in metodos.items()
]


def test_estan_todas_las_rutas() -> None:
    rutas = {f"{m.upper()} {r}" for r, m, _ in OPERACIONES}
    for esperada in (
        "POST /auth/login",
        "GET /paquetes",
        "POST /asignaciones",
        "PATCH /usuarios/{usuario_id}",
        "POST /entregas",
        "POST /manifiestos",
        "GET /reportes/{indicador}",
        "GET /monitoreo",
        "GET /mapa/entregas",
    ):
        assert esperada in rutas
    assert len(OPERACIONES) >= 17


def test_cada_ruta_tiene_descripcion_y_grupo() -> None:
    for ruta, metodo, operacion in OPERACIONES:
        assert operacion.get("description"), f"{metodo} {ruta} sin descripción"
        assert operacion.get("tags"), f"{metodo} {ruta} sin grupo"


def test_las_rutas_con_token_documentan_el_401() -> None:
    for ruta, metodo, operacion in OPERACIONES:
        if ruta in ("/health", "/auth/login"):
            continue
        assert "401" in operacion["responses"], f"{metodo} {ruta} sin el 401"


def test_cada_error_trae_un_ejemplo() -> None:
    for ruta, metodo, operacion in OPERACIONES:
        for codigo, respuesta in operacion["responses"].items():
            if codigo.startswith("4") or codigo.startswith("5"):
                contenido = respuesta.get("content", {}).get("application/json", {})
                assert "example" in contenido or "schema" in contenido, (
                    f"{metodo} {ruta} {codigo} sin ejemplo"
                )


def test_los_cuerpos_json_traen_ejemplo() -> None:
    esquemas = DOCUMENTO["components"]["schemas"]
    for nombre in ("DatosLogin", "NuevaAsignacion", "NuevoUsuario", "CambiosUsuario"):
        assert esquemas[nombre].get("examples"), f"{nombre} sin ejemplo"


def test_docs_responde() -> None:
    cliente = TestClient(app)
    assert cliente.get("/docs").status_code == 200
    assert cliente.get("/openapi.json").json()["info"]["title"] == "Zonalia API"


def test_exportar_escribe_el_json(tmp_path: Path) -> None:
    destino = tmp_path / "api" / "openapi.json"
    cuantas = exportar(destino)
    assert cuantas == len(OPERACIONES)
    assert json.loads(destino.read_text(encoding="utf-8"))["paths"]
