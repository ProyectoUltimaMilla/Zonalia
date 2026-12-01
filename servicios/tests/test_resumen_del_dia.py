"""GET /resumen-del-dia (#43): entregas por zona para el panel de la app."""

from datetime import date

from fastapi.testclient import TestClient

from zonalia.api.fechas import hoy
from zonalia.api.main import app
from zonalia.api.paquetes import obtener_repositorio_paquetes
from zonalia.api.seguridad import crear_token
from zonalia.datos.paquetes import ResumenZona


class RepositorioFalso:
    def __init__(self) -> None:
        self.fechas: list[date] = []

    def resumen_del_dia(self, fecha: date) -> list[ResumenZona]:
        self.fechas.append(fecha)
        return [ResumenZona(1, "Centro", 17, 74, 3, 66, 5)]


def _cliente(repo: RepositorioFalso) -> TestClient:
    app.dependency_overrides[obtener_repositorio_paquetes] = lambda: repo
    return TestClient(app)


def _token(rol: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {crear_token(1, 'x', rol)}"}


def test_supervisor_ve_el_resumen_de_hoy() -> None:
    repo = RepositorioFalso()
    try:
        r = _cliente(repo).get("/resumen-del-dia", headers=_token("supervisor"))
    finally:
        app.dependency_overrides.clear()
    assert r.status_code == 200
    assert r.json()[0] == {
        "zona_id": 1,
        "nombre": "Centro",
        "por_asignar": 17,
        "asignados": 74,
        "en_ruta": 3,
        "entregados": 66,
        "fallidos": 5,
    }
    assert repo.fechas == [hoy()]


def test_se_puede_pedir_otra_fecha() -> None:
    repo = RepositorioFalso()
    try:
        r = _cliente(repo).get(
            "/resumen-del-dia", params={"fecha": "2026-10-21"}, headers=_token("admin")
        )
    finally:
        app.dependency_overrides.clear()
    assert r.status_code == 200
    assert repo.fechas == [date(2026, 10, 21)]


def test_repartidor_no_lo_ve() -> None:
    try:
        r = _cliente(RepositorioFalso()).get("/resumen-del-dia", headers=_token("repartidor"))
    finally:
        app.dependency_overrides.clear()
    assert r.status_code == 403
