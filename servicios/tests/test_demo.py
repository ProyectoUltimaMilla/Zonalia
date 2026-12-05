"""Pruebas de la demostración de fallas (#140): firma de las órdenes, permisos de la API,
apagado por omisión, bitácora y el agente que habla con Docker."""

import json
import threading
import urllib.error
import urllib.request
from http.server import ThreadingHTTPServer

import pytest
from fastapi.testclient import TestClient

from zonalia.api import demo
from zonalia.api.main import app
from zonalia.api.seguridad import crear_token
from zonalia.demo.__main__ import crear_manejador
from zonalia.demo.docker import ACCIONES, Contenedor
from zonalia.demo.firma import es_valida, firmar

LLAVE = "llave-de-prueba-de-la-demo-con-32-caracteres"


def encabezado(rol: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {crear_token(1, 'arturo', rol)}"}


# --- Firma ---------------------------------------------------------------------------


def test_firma_valida_y_vencida():
    hora, firma = firmar(LLAVE, "pausar", 1_000)
    assert es_valida(LLAVE, "pausar", hora, firma, ahora=1_010)
    assert not es_valida(LLAVE, "pausar", hora, firma, ahora=1_031)  # pasó la vigencia
    assert not es_valida(LLAVE, "detener", hora, firma, ahora=1_010)  # otra orden
    assert not es_valida("otra-llave-distinta-de-32-caracteres-xx", "pausar", hora, firma, 1_010)
    assert not es_valida("corta", "pausar", *firmar("corta", "pausar", 1_000), ahora=1_000)
    assert not es_valida(LLAVE, "pausar", "no-es-hora", firma, ahora=1_010)


# --- API -----------------------------------------------------------------------------


class AgentesFalsos:
    def __init__(self, falla: bool = False) -> None:
        self.ordenes: list[tuple[str, str]] = []
        self.falla = falla

    def estado(self, nodo):
        if self.falla:
            raise ConnectionError(f"El agente de {nodo} no respondió")
        return "running"

    def ordenar(self, nodo, accion):
        if self.falla:
            raise ConnectionError(f"El agente de {nodo} no respondió")
        self.ordenes.append((nodo, accion))
        return {"pausar": "paused", "detener": "exited"}.get(accion, "running")


@pytest.fixture
def api(monkeypatch):
    monkeypatch.setenv("DEMO_FALLAS", "activado")
    agentes = AgentesFalsos()
    app.dependency_overrides[demo.obtener_agentes] = lambda: agentes
    yield TestClient(app), agentes
    app.dependency_overrides.clear()


def test_apagada_por_omision_responde_404(api, monkeypatch):
    cliente, agentes = api
    monkeypatch.delenv("DEMO_FALLAS")
    assert cliente.get("/demo/nodos", headers=encabezado("admin")).status_code == 404
    respuesta = cliente.post("/demo/nodos/N3/pausar", headers=encabezado("admin"))
    assert respuesta.status_code == 404
    assert agentes.ordenes == []


@pytest.mark.parametrize("rol", ["supervisor", "repartidor"])
def test_solo_el_admin(api, rol):
    cliente, agentes = api
    assert cliente.post("/demo/nodos/N3/pausar", headers=encabezado(rol)).status_code == 403
    assert cliente.get("/demo/nodos").status_code == 401
    assert agentes.ordenes == []


def test_lista_los_3_escenarios_con_su_estado(api):
    cliente, _ = api
    datos = cliente.get("/demo/nodos", headers=encabezado("admin")).json()
    assert [e["nodo"] for e in datos] == ["N3", "N4", "N2"]
    assert {e["estado"] for e in datos} == {"running"}
    assert datos[2]["acciones"] == ["detener"]


def test_pausar_n3_llega_al_agente_y_queda_en_la_bitacora(api, caplog):
    cliente, agentes = api
    with caplog.at_level("INFO", logger="zonalia.accesos"):
        respuesta = cliente.post("/demo/nodos/N3/pausar", headers=encabezado("admin"))
    assert respuesta.status_code == 200
    assert respuesta.json() == {"nodo": "N3", "accion": "pausar", "estado": "paused"}
    assert agentes.ordenes == [("N3", "pausar")]
    eventos = [json.loads(r.message) for r in caplog.records if "demo_falla" in r.message]
    assert eventos[0]["usuario"] == "arturo"
    assert eventos[0]["resultado"] == "paused"


def test_acciones_fuera_del_escenario(api):
    cliente, agentes = api
    # N2 no se vuelve a arrancar desde aquí: habría dos primarios.
    assert cliente.post("/demo/nodos/N2/arrancar", headers=encabezado("admin")).status_code == 409
    # N1 no existe en la demo y "borrar" no es una acción.
    assert cliente.post("/demo/nodos/N1/detener", headers=encabezado("admin")).status_code == 422
    assert cliente.post("/demo/nodos/N3/borrar", headers=encabezado("admin")).status_code == 422
    assert agentes.ordenes == []


def test_agente_caido_da_502_y_estado_sin_respuesta(api):
    cliente, _ = api
    app.dependency_overrides[demo.obtener_agentes] = lambda: AgentesFalsos(falla=True)
    respuesta = cliente.post("/demo/nodos/N4/detener", headers=encabezado("admin"))
    assert respuesta.status_code == 502
    datos = cliente.get("/demo/nodos", headers=encabezado("admin")).json()
    assert {e["estado"] for e in datos} == {"sin_respuesta"}


def test_cliente_sin_direccion_configurada():
    with pytest.raises(ConnectionError):
        demo.ClienteAgentes(LLAVE, {"N3": ""}).estado("N3")
    with pytest.raises(ConnectionError):
        demo.ClienteAgentes(LLAVE, {"N3": "file:///etc/passwd"}).estado("N3")


# --- Agente --------------------------------------------------------------------------


class ContenedorFalso(Contenedor):
    def __init__(self) -> None:
        super().__init__("zonalia-db-replica-1")
        self.acciones: list[str] = []

    def estado(self) -> str:
        return "paused" if self.acciones[-1:] == ["pausar"] else "running"

    def hacer(self, accion: str) -> str:
        ACCIONES[accion]  # KeyError si no está en la lista, igual que el real
        self.acciones.append(accion)
        return self.estado()


@pytest.fixture
def agente():
    contenedor = ContenedorFalso()
    servidor = ThreadingHTTPServer(("127.0.0.1", 0), crear_manejador(LLAVE, contenedor))
    hilo = threading.Thread(target=servidor.serve_forever, daemon=True)
    hilo.start()
    yield f"http://127.0.0.1:{servidor.server_address[1]}", contenedor
    servidor.shutdown()


def test_el_cliente_de_la_api_habla_con_el_agente(agente):
    url, contenedor = agente
    cliente = demo.ClienteAgentes(LLAVE, {"N3": url})
    assert cliente.ordenar("N3", "pausar") == "paused"
    assert cliente.estado("N3") == "paused"
    assert contenedor.acciones == ["pausar"]


def test_el_agente_rechaza_firma_mala_y_rutas_desconocidas(agente):
    url, contenedor = agente
    otra = demo.ClienteAgentes("una-llave-distinta-con-mas-de-32-caracteres", {"N3": url})
    with pytest.raises(ConnectionError):
        otra.ordenar("N3", "pausar")
    peticion = urllib.request.Request(f"{url}/accion/borrar", method="POST")
    with pytest.raises(urllib.error.HTTPError) as error:
        urllib.request.urlopen(peticion, timeout=5)  # noqa: S310
    assert error.value.code == 404
    assert contenedor.acciones == []


def test_contenedor_real_usa_rutas_fijas_de_docker(monkeypatch):
    contenedor = Contenedor("zonalia-mongo-1")
    pedidas: list[tuple[str, str]] = []

    def pedir(metodo, ruta):
        pedidas.append((metodo, ruta))
        if metodo == "GET":
            return 200, json.dumps({"State": {"Status": "exited"}}).encode()
        return 204, b""

    monkeypatch.setattr(contenedor, "_pedir", pedir)
    assert contenedor.hacer("detener") == "exited"
    assert pedidas[0] == ("POST", "/containers/zonalia-mongo-1/stop")
    with pytest.raises(KeyError):
        contenedor.hacer("rm -rf /")
