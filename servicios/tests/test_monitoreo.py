"""Pruebas del monitoreo de nodos (#32): medición de cada servicio, nodo caído y GET /monitoreo."""

from datetime import UTC, datetime, timedelta

import psycopg
import pytest
from fastapi.testclient import TestClient
from pymongo.errors import ServerSelectionTimeoutError

from zonalia.api.main import app
from zonalia.api.monitoreo import obtener_repositorio_monitoreo
from zonalia.api.seguridad import crear_token
from zonalia.datos.monitoreo import resumir
from zonalia.monitoreo.medicion import medir_api, medir_mongo, medir_postgres

AHORA = datetime(2026, 11, 29, 18, 0, tzinfo=UTC)


class ConexionFalsa:
    def __init__(self, fila):
        self.fila = fila

    def __enter__(self):
        return self

    def __exit__(self, *args):
        return None

    def execute(self, consulta):
        return self

    def fetchone(self):
        return self.fila


def test_postgres_primario_y_replica():
    primario = medir_postgres("N2", "h", lambda _: ConexionFalsa((False, 7, 50 * 1048576, 0.004)))
    assert primario["arriba"] and primario["rol"] == "primario"
    assert (primario["conexiones"], primario["tamano_mb"], primario["retraso_replica_s"]) == (
        7,
        50.0,
        0.0,
    )
    replica = medir_postgres("N3", "h", lambda _: ConexionFalsa((True, 2, 1048576, 1.5)))
    assert replica["rol"] == "replica" and replica["retraso_replica_s"] == 1.5
    sin_replicas = medir_postgres("N2", "h", lambda _: ConexionFalsa((False, 1, 0, None)))
    assert sin_replicas["retraso_replica_s"] is None


def test_postgres_caido_no_lanza_error():
    def no_responde(_):
        raise psycopg.OperationalError("connection timeout")

    medicion = medir_postgres("N3", "10.10.0.3", no_responde)
    assert medicion == medicion | {"nodo": "N3", "arriba": False, "motivo": "OperationalError"}


class MongoFalso:
    def __init__(self, caido=False):
        self.caido = caido
        self.admin = self

    def __getitem__(self, _):
        return self

    def command(self, nombre):
        if self.caido:
            raise ServerSelectionTimeoutError("sin respuesta")
        return (
            {"connections": {"current": 4}}
            if nombre == "serverStatus"
            else {"dataSize": 3 * 1048576}
        )


def test_mongo_arriba_y_caido():
    assert medir_mongo("N4", MongoFalso()) | {"medido_en": None} == {
        "nodo": "N4",
        "servicio": "mongodb",
        "medido_en": None,
        "arriba": True,
        "conexiones": 4,
        "tamano_mb": 3.0,
    }
    assert medir_mongo("N4", MongoFalso(caido=True))["arriba"] is False


class RespuestaFalsa:
    status = 200

    def __enter__(self):
        return self

    def __exit__(self, *args):
        return None


def test_api_arriba_y_caida():
    assert medir_api("N1", "https://n1", lambda *a, **k: RespuestaFalsa())["arriba"] is True

    def sin_red(*args, **kwargs):
        raise TimeoutError("timed out")

    assert medir_api("N1", "https://n1", sin_red)["motivo"] == "TimeoutError"


def test_resumir_siempre_da_los_4_nodos():
    ultimas = {
        "N1": {"arriba": True, "medido_en": AHORA - timedelta(seconds=30), "respuesta_ms": 9.0},
        "N2": {"arriba": False, "medido_en": AHORA - timedelta(seconds=30), "motivo": "x"},
        # Sin zona horaria, como las regresa pymongo.
        "N3": {"arriba": True, "medido_en": (AHORA - timedelta(minutes=10)).replace(tzinfo=None)},
    }
    estados = {r["nodo"]: r["estado"] for r in resumir(ultimas, AHORA)}
    assert estados == {"N1": "arriba", "N2": "caido", "N3": "sin_datos", "N4": "sin_datos"}


class RepositorioFalso:
    def __init__(self, ultimas=None, error=None):
        self._ultimas, self._error = ultimas or {}, error

    def ultimas(self):
        if self._error:
            raise self._error
        return self._ultimas


@pytest.fixture
def cliente():
    yield TestClient(app)
    app.dependency_overrides.clear()


def encabezado(rol):
    return {"Authorization": f"Bearer {crear_token(1, 'u', rol)}"}


def test_endpoint_muestra_los_4_y_el_caido(cliente):
    ahora = datetime.now(UTC)
    ultimas = {n: {"arriba": True, "medido_en": ahora, "servicio": "x"} for n in ("N1", "N2", "N4")}
    ultimas["N3"] = {"arriba": False, "medido_en": ahora, "motivo": "OperationalError"}
    app.dependency_overrides[obtener_repositorio_monitoreo] = lambda: RepositorioFalso(ultimas)
    respuesta = cliente.get("/monitoreo", headers=encabezado("admin"))
    assert respuesta.status_code == 200
    cuerpo = respuesta.json()
    assert [r["nodo"] for r in cuerpo] == ["N1", "N2", "N3", "N4"]
    assert cuerpo[2]["estado"] == "caido" and cuerpo[2]["motivo"] == "OperationalError"


def test_endpoint_solo_admin_y_mongo_caido(cliente):
    app.dependency_overrides[obtener_repositorio_monitoreo] = lambda: RepositorioFalso(
        error=ServerSelectionTimeoutError("x")
    )
    assert cliente.get("/monitoreo", headers=encabezado("supervisor")).status_code == 403
    assert cliente.get("/monitoreo", headers=encabezado("admin")).status_code == 503
