"""Pruebas del mapa de entregas (#54): quién ve qué puntos, filtros y que no salgan datos
personales del destinatario. La base se reemplaza por objetos en memoria."""

from datetime import UTC, date, datetime
from decimal import Decimal

import pytest
from fastapi.testclient import TestClient

from zonalia.api.main import app
from zonalia.api.mapa import obtener_repositorio_mapa
from zonalia.api.seguridad import crear_token
from zonalia.datos.mapa import MAXIMO_PUNTOS, PuntoEntrega, RepositorioMapa

PUNTO = PuntoEntrega(
    "JT0001",
    2,
    "Norte",
    "entregado",
    Decimal("21.9100"),
    Decimal("-102.2900"),
    datetime(2026, 12, 4, 17, 30, tzinfo=UTC),
)


class RepositorioFalso:
    def __init__(self) -> None:
        self.llamadas: list[tuple[date, int | None, int | None]] = []

    def puntos(self, fecha, zona_id=None, repartidor_id=None):
        self.llamadas.append((fecha, zona_id, repartidor_id))
        return [PUNTO]


@pytest.fixture
def entorno():
    repositorio = RepositorioFalso()
    app.dependency_overrides[obtener_repositorio_mapa] = lambda: repositorio
    yield TestClient(app), repositorio
    app.dependency_overrides.clear()


def encabezado(rol: str, usuario_id: int = 7) -> dict[str, str]:
    return {"Authorization": f"Bearer {crear_token(usuario_id, 'u', rol)}"}


@pytest.mark.parametrize("rol", ["admin", "supervisor"])
def test_admin_y_supervisor_ven_todas(entorno, rol):
    cliente, repositorio = entorno
    respuesta = cliente.get("/mapa/entregas?fecha=2026-12-04&zona_id=2", headers=encabezado(rol))
    assert respuesta.status_code == 200
    assert repositorio.llamadas == [(date(2026, 12, 4), 2, None)]
    punto = respuesta.json()[0]
    assert punto["guia"] == "JT0001"
    assert float(punto["latitud"]) == pytest.approx(21.91)


def test_repartidor_solo_ve_las_suyas(entorno):
    cliente, repositorio = entorno
    respuesta = cliente.get("/mapa/entregas", headers=encabezado("repartidor", 9))
    assert respuesta.status_code == 200
    _, zona, repartidor = repositorio.llamadas[0]
    assert (zona, repartidor) == (None, 9)


def test_no_salen_datos_del_destinatario(entorno):
    cliente, _ = entorno
    punto = cliente.get("/mapa/entregas", headers=encabezado("admin")).json()[0]
    assert set(punto) == {
        "guia",
        "zona_id",
        "zona",
        "resultado",
        "latitud",
        "longitud",
        "registrada_en",
    }


def test_sin_token_401_y_rol_desconocido_403(entorno):
    cliente, _ = entorno
    assert cliente.get("/mapa/entregas").status_code == 401
    assert cliente.get("/mapa/entregas", headers=encabezado("analista")).status_code == 403


@pytest.mark.parametrize("consulta", ["zona_id=9", "zona_id=0", "fecha=ayer", "zona_id=1%27"])
def test_parametros_invalidos_422(entorno, consulta):
    cliente, repositorio = entorno
    respuesta = cliente.get(f"/mapa/entregas?{consulta}", headers=encabezado("admin"))
    assert respuesta.status_code == 422
    assert repositorio.llamadas == []


class ConexionFalsa:
    def __init__(self, filas):
        self.filas = filas
        self.consultas: list[tuple[str, tuple]] = []

    def __enter__(self):
        return self

    def __exit__(self, *args):
        return False

    def execute(self, consulta, parametros):
        self.consultas.append((consulta, parametros))
        return self

    def fetchall(self):
        return self.filas


def test_repositorio_arma_la_consulta_con_parametros():
    fila = (
        "JT0001",
        2,
        "Norte",
        "entregado",
        Decimal("21.91"),
        Decimal("-102.29"),
        datetime(2026, 12, 4, tzinfo=UTC),
    )
    conexion = ConexionFalsa([fila])
    puntos = RepositorioMapa(lambda: conexion).puntos(date(2026, 12, 4), 2, 9)
    assert puntos == [PuntoEntrega(*fila)]
    consulta, parametros = conexion.consultas[0]
    assert "e.latitud IS NOT NULL" in consulta
    assert "descifrar" not in consulta and "destinatario" not in consulta
    assert parametros == (date(2026, 12, 4), 2, 9, MAXIMO_PUNTOS)


def test_repositorio_sin_filtros():
    conexion = ConexionFalsa([])
    assert RepositorioMapa(lambda: conexion).puntos(date(2026, 12, 4)) == []
    assert conexion.consultas[0][1] == (date(2026, 12, 4), MAXIMO_PUNTOS)
