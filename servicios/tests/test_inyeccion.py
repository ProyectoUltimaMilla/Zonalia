"""Pruebas de inyección SQL y NoSQL (#37): login, filtros, manifiesto y entregas.

Tres niveles:
1. La API rechaza o trata como texto las entradas maliciosas (nunca un 500).
2. Los repositorios mandan lo que escribe el usuario como PARÁMETRO, nunca pegado al SQL.
3. Contra la base real (solo si ZONALIA_PRUEBA_BD=1): los ataques no leen ni borran nada.
"""

import csv
import json
import os
from pathlib import Path
from uuid import uuid4

import psycopg
import pytest
from fastapi.testclient import TestClient

from zonalia.api.auth import obtener_repositorio_usuarios
from zonalia.api.entregas import obtener_registro_eventos, obtener_repositorio_entregas
from zonalia.api.main import app
from zonalia.api.seguridad import crear_token
from zonalia.datos.importadores import (
    ImportadorCSV,
    ImportadorJSON,
    ManifiestoInvalidoError,
    cargar_catalogo,
)
from zonalia.datos.paquetes import RepositorioPaquetes
from zonalia.datos.usuarios import RepositorioUsuariosPostgres, conninfo_desde_entorno
from zonalia.dominio.clasificador import Clasificador

# Ataques clásicos de inyección SQL (OWASP).
ATAQUES_SQL = [
    "' OR '1'='1",
    "admin'--",
    "' OR 1=1--",
    "'; DROP TABLE usuario; --",
    "' UNION SELECT usuario_id, nombre_usuario, hash_contrasena, rol, activo FROM usuario--",
    "1; SELECT pg_sleep(5)",
    "\\'; DELETE FROM paquete; --",
]

# Ataques de inyección NoSQL: operadores de MongoDB en lugar de texto.
ATAQUES_NOSQL = [{"$ne": None}, {"$gt": ""}, {"$where": "sleep(5000)"}, ["admin"]]

CATALOGO = Path(__file__).resolve().parents[2] / "db" / "catalogos" / "colonias_ags.csv"
FILA_BUENA = {
    "guia": "JT9900000001",
    "fecha_recepcion": "2026-11-29",
    "destinatario": "Persona Ficticia Uno",
    "telefono": "4490000001",
    "calle_numero": "Calle Uno 101",
    "referencias": "",
    "colonia": "Aguascalientes Centro",
    "codigo_postal": "20000",
    "peso_kg": "1.20",
}


@pytest.fixture
def cliente():
    yield TestClient(app)
    app.dependency_overrides.clear()


def encabezado(rol: str, usuario_id: int = 1) -> dict[str, str]:
    return {"Authorization": f"Bearer {crear_token(usuario_id, 'u', rol)}"}


class ConexionEspia:
    """Conexión falsa que guarda cada consulta y sus parámetros."""

    def __init__(self) -> None:
        self.consultas: list[tuple[str, object]] = []

    def __enter__(self):
        return self

    def __exit__(self, *args):
        return None

    def execute(self, consulta, parametros=None):
        self.consultas.append((str(consulta), parametros))
        return self

    def fetchone(self):
        return None

    def fetchall(self):
        return []


# --- 1. Login ---------------------------------------------------------------------------


class UsuariosEspia:
    def __init__(self) -> None:
        self.buscados: list[str] = []

    def buscar_por_nombre(self, nombre_usuario):
        self.buscados.append(nombre_usuario)
        return None


@pytest.mark.parametrize("ataque", ATAQUES_SQL)
def test_login_con_inyeccion_sql_no_entra(cliente, ataque):
    espia = UsuariosEspia()
    app.dependency_overrides[obtener_repositorio_usuarios] = lambda: espia
    respuesta = cliente.post("/auth/login", json={"nombre_usuario": ataque, "contrasena": ataque})
    # 401: llegó como texto y no encontró a nadie; 422: es más largo que un usuario válido.
    assert respuesta.status_code in (401, 422)
    if respuesta.status_code == 401:
        assert espia.buscados == [ataque]  # llegó como texto, tal cual


@pytest.mark.parametrize("ataque", ATAQUES_NOSQL)
def test_login_con_operadores_nosql_se_rechaza(cliente, ataque):
    app.dependency_overrides[obtener_repositorio_usuarios] = UsuariosEspia
    for campo in ("nombre_usuario", "contrasena"):
        cuerpo = {"nombre_usuario": "admin", "contrasena": "x"} | {campo: ataque}
        assert cliente.post("/auth/login", json=cuerpo).status_code == 422


def test_login_rechaza_textos_enormes(cliente):
    """Una contraseña de 1 MB haría trabajar a argon2 por cada intento (abuso de CPU)."""
    app.dependency_overrides[obtener_repositorio_usuarios] = UsuariosEspia
    enorme = "a" * 1_000_000
    respuesta = cliente.post("/auth/login", json={"nombre_usuario": "admin", "contrasena": enorme})
    assert respuesta.status_code == 422


def test_el_login_manda_el_usuario_como_parametro(monkeypatch):
    espia = ConexionEspia()
    monkeypatch.setattr(psycopg, "connect", lambda *_a, **_k: espia)
    RepositorioUsuariosPostgres("dbname=x").buscar_por_nombre(ATAQUES_SQL[0])
    consulta, parametros = espia.consultas[0]
    assert ATAQUES_SQL[0] not in consulta
    assert parametros == (ATAQUES_SQL[0],)


# --- 2. Filtros de paquetes -------------------------------------------------------------


@pytest.mark.parametrize(
    "filtro",
    [
        {"estado": "recibido' OR '1'='1"},
        {"zona_id": "1 OR 1=1"},
        {"zona_id": "1; DROP TABLE paquete"},
        {"limite": "50; DELETE FROM paquete"},
        {"estado": json.dumps({"$ne": None})},
    ],
)
def test_filtros_de_paquetes_con_ataques_dan_422(cliente, filtro):
    respuesta = cliente.get("/paquetes", params=filtro, headers=encabezado("supervisor"))
    assert respuesta.status_code == 422


def test_el_filtro_viaja_como_parametro():
    espia = ConexionEspia()
    RepositorioPaquetes(lambda: espia).paquetes(1, "recibido' OR '1'='1", 10)
    consulta, parametros = espia.consultas[0]
    assert "OR '1'='1" not in consulta
    assert parametros["estado"] == "recibido' OR '1'='1"


# --- 3. Manifiesto (#22) ----------------------------------------------------------------


@pytest.fixture(scope="module")
def clasificador() -> Clasificador:
    return Clasificador(cargar_catalogo(CATALOGO))


def test_manifiesto_con_sql_en_los_campos_se_guarda_como_texto(clasificador, tmp_path):
    fila = FILA_BUENA | {"destinatario": ATAQUES_SQL[3], "referencias": ATAQUES_SQL[0]}
    ruta = tmp_path / "m.json"
    ruta.write_text(json.dumps([fila]), encoding="utf-8")
    resultado = ImportadorJSON(clasificador).importar(ruta)
    assert resultado.resumen["aceptados"] == 1
    assert resultado.aceptados.loc[0, "destinatario"] == ATAQUES_SQL[3]


@pytest.mark.parametrize("ataque", ATAQUES_NOSQL)
def test_manifiesto_json_con_operadores_se_rechaza(clasificador, tmp_path, ataque):
    ruta = tmp_path / "m.json"
    ruta.write_text(json.dumps([FILA_BUENA | {"guia": ataque}]), encoding="utf-8")
    with pytest.raises(ManifiestoInvalidoError, match="guia"):
        ImportadorJSON(clasificador).importar(ruta)


def test_rechazados_no_llevan_formulas_de_excel(clasificador, tmp_path):
    """Inyección de fórmulas (CSV injection): el supervisor abre los rechazados en Excel."""
    formula = '=HYPERLINK("http://malo.example","Clic")'
    entrada = tmp_path / "m.csv"
    with open(entrada, "w", newline="", encoding="utf-8") as archivo:
        escritor = csv.DictWriter(archivo, fieldnames=list(FILA_BUENA))
        escritor.writeheader()
        escritor.writerow(FILA_BUENA | {"guia": "", "destinatario": formula, "referencias": "+1+1"})
    resultado = ImportadorCSV(clasificador).importar(entrada)
    salida = tmp_path / "rechazados.csv"
    resultado.escribir_rechazados(salida)
    texto = salida.read_text(encoding="utf-8")
    assert "'=HYPERLINK" in texto and "'+1+1" in texto
    assert ",=HYPERLINK" not in texto


# --- 4. Entregas (#27) ------------------------------------------------------------------


class EntregasEspia:
    def __init__(self) -> None:
        self.recibidas = []

    def registrar(self, entrega, repartidor_id, fecha):
        self.recibidas.append(entrega)
        raise AssertionError("no debe llegar aquí")


@pytest.mark.parametrize(
    "campo,valor",
    [
        ("paquete_id", "1 OR 1=1"),
        ("zona_id", "1; DROP TABLE entrega"),
        ("clave_idempotencia", "' OR '1'='1"),
        ("resultado", "entregado' --"),
        ("latitud", "21.8; DELETE FROM entrega"),
    ],
)
def test_entregas_con_ataques_dan_422(cliente, campo, valor):
    espia = EntregasEspia()
    app.dependency_overrides[obtener_repositorio_entregas] = lambda: espia
    app.dependency_overrides[obtener_registro_eventos] = lambda: None
    datos = {
        "zona_id": "1",
        "paquete_id": "1",
        "resultado": "fallido",
        "motivo_fallo": "Nadie en casa",
        "clave_idempotencia": str(uuid4()),
    } | {campo: valor}
    respuesta = cliente.post("/entregas", data=datos, headers=encabezado("repartidor", 5))
    assert respuesta.status_code == 422
    assert espia.recibidas == []


def test_motivo_con_operadores_mongo_llega_como_texto(cliente):
    """El motivo va a MongoDB (#27): aunque traiga {"$gt": ""}, es solo un texto."""

    class EventosEspia:
        eventos: list = []

        def registrar(self, evento):
            self.eventos.append(evento)
            return True

    class Repo:
        def registrar(self, entrega, repartidor_id, fecha):
            from datetime import UTC, datetime

            from zonalia.datos.entregas import EntregaGuardada

            return EntregaGuardada(1, 1, 1, "fallido", datetime.now(UTC), None, None, None), False

    eventos = EventosEspia()
    app.dependency_overrides[obtener_repositorio_entregas] = Repo
    app.dependency_overrides[obtener_registro_eventos] = lambda: eventos
    ataque = '{"$gt": ""}'
    datos = {
        "zona_id": "1",
        "paquete_id": "1",
        "resultado": "fallido",
        "motivo_fallo": ataque,
        "clave_idempotencia": str(uuid4()),
    }
    assert (
        cliente.post("/entregas", data=datos, headers=encabezado("repartidor", 5)).status_code
        == 201
    )
    assert eventos.eventos[-1]["motivo"] == ataque
    assert isinstance(eventos.eventos[-1]["motivo"], str)


# --- 5. Contra la base real -------------------------------------------------------------

con_bd = pytest.mark.skipif(
    os.environ.get("ZONALIA_PRUEBA_BD") != "1",
    reason="Necesita la base levantada (ZONALIA_PRUEBA_BD=1); ver docs/seguridad/inyeccion.md",
)


@con_bd
def test_bd_real_login_con_inyeccion_no_encuentra_a_nadie():
    repositorio = RepositorioUsuariosPostgres(conninfo_desde_entorno())
    for ataque in ATAQUES_SQL:
        assert repositorio.buscar_por_nombre(ataque) is None


@con_bd
def test_bd_real_filtros_no_leen_ni_borran_de_mas():
    conninfo = conninfo_desde_entorno()
    repositorio = RepositorioPaquetes(lambda: psycopg.connect(conninfo))
    with psycopg.connect(conninfo) as conexion:
        antes = conexion.execute("SELECT count(*) FROM paquete").fetchone()[0]
    for ataque in ATAQUES_SQL:
        assert repositorio.paquetes(None, ataque, 500) == []
    with psycopg.connect(conninfo) as conexion:
        despues = conexion.execute("SELECT count(*) FROM paquete").fetchone()[0]
        tablas = conexion.execute("SELECT count(*) FROM pg_tables WHERE tablename = 'usuario'")
        assert tablas.fetchone()[0] == 1
    assert antes == despues > 0
