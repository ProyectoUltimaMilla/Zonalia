"""Pruebas de POST /manifiestos (#30) con el manifiesto sucio de ejemplo del #22."""

from pathlib import Path

import pandas as pd
import pytest
from fastapi.testclient import TestClient

from zonalia.api.main import app
from zonalia.api.manifiestos import obtener_repositorio_manifiestos
from zonalia.api.seguridad import crear_token
from zonalia.datos.importadores import cargar_catalogo
from zonalia.datos.manifiestos import (
    ManifiestoGuardado,
    ManifiestoRepetidoError,
    ManifiestoSinPaquetesNuevosError,
    RepositorioManifiestos,
)

DATOS = Path(__file__).parent / "datos"
CATALOGO = Path(__file__).resolve().parents[2] / "db" / "catalogos" / "colonias_ags.csv"


class RepositorioFalso:
    def __init__(self, en_base: set[str] | None = None) -> None:
        self.en_base = en_base or set()
        self.archivos: set[tuple[int, str]] = set()
        self.guardado: pd.DataFrame | None = None

    def catalogo(self):
        return cargar_catalogo(CATALOGO)

    def guardar(self, aceptados, paqueteria_id, archivo, usuario_id):
        if (paqueteria_id, archivo) in self.archivos:
            raise ManifiestoRepetidoError(f"El archivo {archivo} ya se importó")
        self.archivos.add((paqueteria_id, archivo))
        self.guardado = aceptados
        ya = [g for g in aceptados["guia"] if g in self.en_base]
        if len(ya) == len(aceptados):
            raise ManifiestoSinPaquetesNuevosError(ya)
        return ManifiestoGuardado(77, len(aceptados) - len(ya), ya)


@pytest.fixture
def entorno():
    repositorio = RepositorioFalso()
    app.dependency_overrides[obtener_repositorio_manifiestos] = lambda: repositorio
    yield TestClient(app), repositorio
    app.dependency_overrides.clear()


def subir(cliente, nombre, contenido, rol="supervisor"):
    token = crear_token(2, "supervisor1", rol)
    return cliente.post(
        "/manifiestos",
        files={"archivo": (nombre, contenido)},
        data={"paqueteria_id": "1"},
        headers={"Authorization": f"Bearer {token}"},
    )


@pytest.mark.parametrize("nombre", ["manifiesto_sucio.csv", "manifiesto_sucio.json"])
def test_importa_y_devuelve_los_rechazados_en_json(entorno, nombre):
    cliente, repositorio = entorno
    respuesta = subir(cliente, nombre, (DATOS / nombre).read_bytes())
    assert respuesta.status_code == 201
    cuerpo = respuesta.json()
    assert cuerpo["manifiesto_id"] == 77
    assert cuerpo["guardados"] == 4
    assert cuerpo["duplicados_en_archivo"] == 1
    assert len(cuerpo["rechazados"]) == 6
    assert all(fila["motivo"] for fila in cuerpo["rechazados"])
    # Lo que llega al repositorio ya trae la zona de cada paquete.
    assert set(repositorio.guardado.columns) >= {"zona_id", "colonia_id"}


def test_el_mismo_archivo_dos_veces_da_409(entorno):
    cliente, _ = entorno
    contenido = (DATOS / "manifiesto_sucio.csv").read_bytes()
    assert subir(cliente, "dia.csv", contenido).status_code == 201
    assert subir(cliente, "dia.csv", contenido).status_code == 409


def test_guias_ya_registradas_se_reportan(entorno):
    cliente, repositorio = entorno
    repositorio.en_base = {"JT9900000001"}
    cuerpo = subir(cliente, "m.csv", (DATOS / "manifiesto_sucio.csv").read_bytes()).json()
    assert cuerpo["guardados"] == 3
    assert {"guia": "JT9900000001", "motivo": "La guía ya estaba registrada"} in cuerpo[
        "rechazados"
    ]


def test_fecha_mal_escrita_se_rechaza(entorno):
    cliente, _ = entorno
    lineas = (DATOS / "manifiesto_sucio.csv").read_text(encoding="utf-8").splitlines()
    lineas[1] = lineas[1].replace("2026-11-26", "26/11/2026")
    cuerpo = subir(cliente, "m.csv", "\n".join(lineas).encode()).json()
    assert cuerpo["guardados"] == 3
    assert any(f["motivo"].startswith("Fecha inválida") for f in cuerpo["rechazados"])


@pytest.mark.parametrize(
    ("nombre", "contenido", "codigo"),
    [
        ("m.xlsx", b"PK", 415),
        ("m.csv", b"a" * (2 * 1024 * 1024 + 1), 413),
        ("m.csv", b"guia,destinatario\nJT1,Ana\n", 422),  # faltan columnas
        ("m.json", b'{"no": "es lista"}', 422),
    ],
)
def test_archivos_invalidos(entorno, nombre, contenido, codigo):
    cliente, _ = entorno
    assert subir(cliente, nombre, contenido).status_code == codigo


def test_sin_filas_buenas_da_422_con_los_rechazados(entorno):
    cliente, repositorio = entorno
    encabezado = (DATOS / "manifiesto_sucio.csv").read_text(encoding="utf-8").splitlines()[0]
    csv = encabezado + "\n"
    csv += "JT1,2026-11-29,Ana,,Calle 1,,No existe,99999,1\n"
    respuesta = subir(cliente, "m.csv", csv.encode())
    assert respuesta.status_code == 422
    assert len(respuesta.json()["detail"]["rechazados"]) == 1
    assert repositorio.guardado is None


def test_el_repartidor_no_importa(entorno):
    cliente, _ = entorno
    contenido = (DATOS / "manifiesto_sucio.csv").read_bytes()
    assert subir(cliente, "m.csv", contenido, rol="repartidor").status_code == 403


class ConexionFalsa:
    def __init__(self, respuestas):
        self.respuestas = list(respuestas)
        self.consultas = []

    def __enter__(self):
        return self

    def __exit__(self, *args):
        return None

    def execute(self, consulta, parametros=None):
        self.consultas.append((consulta, parametros))
        return self

    def fetchone(self):
        return self.respuestas.pop(0)


def test_repositorio_guarda_paquete_y_destinatario_y_salta_repetidas():
    aceptados = pd.DataFrame(
        [
            {
                "guia": "A1",
                "fecha_recepcion": "2026-11-29",
                "destinatario": "Ana",
                "telefono": "",
                "calle_numero": "C 1",
                "referencias": "",
                "peso_kg": "1.5",
                "zona_id": 1,
                "colonia_id": 10,
            },
            {
                "guia": "A2",
                "fecha_recepcion": "2026-11-28",
                "destinatario": "Beto",
                "telefono": "449",
                "calle_numero": "C 2",
                "referencias": "x",
                "peso_kg": "",
                "zona_id": 2,
                "colonia_id": 20,
            },
        ]
    )
    # fetchone de: manifiesto, paquete A1 (nuevo) y paquete A2 (ya estaba)
    conexion = ConexionFalsa([(5,), (100,), None])
    guardado = RepositorioManifiestos(lambda: conexion).guardar(aceptados, 1, "m.csv", 2)
    assert (guardado.manifiesto_id, guardado.guardados, guardado.ya_registradas) == (5, 1, ["A2"])
    assert conexion.consultas[0][1] == ("2",)
    assert conexion.consultas[1][1][1] == "2026-11-28"  # la fecha más antigua del archivo
    assert conexion.consultas[3][1] == (1, 100, "Ana", None, "C 1", None)


def test_si_todas_las_guias_ya_estaban_no_se_crea_manifiesto(entorno):
    cliente, repositorio = entorno
    repositorio.en_base = {"JT9900000001", "JT9900000002", "JT9900000003", "JT9900000004"}
    respuesta = subir(cliente, "otra-vez.csv", (DATOS / "manifiesto_sucio.csv").read_bytes())
    assert respuesta.status_code == 409
    assert len(respuesta.json()["detail"]["rechazados"]) == 10


def test_repositorio_deshace_si_no_hay_paquetes_nuevos():
    aceptados = pd.DataFrame(
        [
            {
                "guia": "A1",
                "fecha_recepcion": "2026-11-29",
                "destinatario": "Ana",
                "telefono": "",
                "calle_numero": "C 1",
                "referencias": "",
                "peso_kg": "",
                "zona_id": 1,
                "colonia_id": 10,
            }
        ]
    )
    with pytest.raises(ManifiestoSinPaquetesNuevosError):
        RepositorioManifiestos(lambda: ConexionFalsa([(5,), None])).guardar(aceptados, 1, "m", 2)
