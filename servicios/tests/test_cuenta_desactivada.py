"""Un token deja de servir en cuanto se desactiva la cuenta (#96)."""

import psycopg
import pytest
from fastapi.testclient import TestClient

from zonalia.api import seguridad
from zonalia.api.main import app
from zonalia.api.seguridad import crear_token


def _encabezado(usuario_id: int = 5, rol: str = "repartidor") -> dict[str, str]:
    return {"Authorization": f"Bearer {crear_token(usuario_id, 'rep01', rol)}"}


def test_cuenta_activa_entra() -> None:
    respuesta = TestClient(app).get("/auth/yo", headers=_encabezado())
    assert respuesta.status_code == 200


def test_token_de_cuenta_desactivada_da_401(monkeypatch: pytest.MonkeyPatch) -> None:
    # El token se firmó cuando la cuenta estaba activa y todavía no caduca (8 h)...
    encabezado = _encabezado()
    # ...pero el administrador la dio de baja después.
    monkeypatch.setattr(seguridad, "cuenta_activa", lambda usuario_id: usuario_id != 5)
    respuesta = TestClient(app).get("/auth/yo", headers=encabezado)
    assert respuesta.status_code == 401
    assert respuesta.json()["detail"] == "Tu cuenta está desactivada"


def test_baja_tambien_cierra_las_demas_rutas(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(seguridad, "cuenta_activa", lambda _usuario_id: False)
    respuesta = TestClient(app).get("/mi-ruta", headers=_encabezado())
    assert respuesta.status_code == 401


def test_sin_base_responde_503_y_no_deja_pasar(monkeypatch: pytest.MonkeyPatch) -> None:
    def base_caida(_usuario_id: int) -> bool:
        raise psycopg.OperationalError("sin conexión")

    monkeypatch.setattr(seguridad, "cuenta_activa", base_caida)
    respuesta = TestClient(app).get("/auth/yo", headers=_encabezado())
    assert respuesta.status_code == 503
