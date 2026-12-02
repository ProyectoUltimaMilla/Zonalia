"""Lectura de datos del análisis y armado de los reportes (#36), con bases falsas (#49).

Las bases falsas contestan lo mismo que PostgreSQL y MongoDB: así se prueba cómo se unen
los datos sin levantar Docker. Con la base real lo prueba test_analisis.py por la API.
"""

from datetime import UTC, datetime, timedelta
from types import SimpleNamespace

import pandas as pd
import pytest
from pymongo.errors import PyMongoError

from zonalia.analisis import datos_analisis as datos
from zonalia.analisis import reportes
from zonalia.datos import eventos

INICIO = datetime(2026, 11, 2, 9, 0, tzinfo=UTC)

# Lo que regresaría PostgreSQL a cada consulta: (columnas, filas).
RESPUESTAS = {
    datos.SQL_ZONAS: (["zona_id", "nombre"], [(1, "Centro"), (2, "Norte")]),
    datos.SQL_REPARTIDORES: (["usuario_id", "nombre_usuario"], [(10, "rep1"), (11, "rep2")]),
    datos.SQL_COLONIAS: (
        ["colonia_id", "colonia", "zona"],
        [(100, "Centro (20000)", "Centro"), (200, "Bosques (20120)", "Norte")],
    ),
    datos.SQL_PAQUETES_POR_DIA: (
        ["fecha", "zona", "paquetes"],
        [
            ((INICIO + timedelta(days=d)).date(), z, 30 + d)
            for d in range(16)
            for z in ("Centro", "Norte")
        ],
    ),
}


class ConexionFalsa:
    def __init__(self) -> None:
        self.consultas: list[str] = []

    def __enter__(self):
        return self

    def __exit__(self, *_):
        return False

    def execute(self, consulta: str):
        self.consultas.append(consulta)
        columnas, filas = RESPUESTAS[consulta]
        return SimpleNamespace(
            description=[SimpleNamespace(name=c) for c in columnas],
            fetchall=lambda: filas,
        )


class ColeccionFalsa:
    def __init__(self, documentos: list[dict]) -> None:
        self.documentos = documentos
        self.filtros: list[dict] = []

    def find(self, filtro: dict, proyeccion: dict):
        self.filtros.append(filtro)
        campos = [c for c, v in proyeccion.items() if v]
        return [{c: d[c] for c in campos if c in d} for d in self.documentos]


def entrega(paquete: int, zona: int, repartidor: int, minuto: int, resultado: str) -> dict:
    return {
        "tipo": "entrega",
        "zona_id": zona,
        "paquete_id": paquete,
        "repartidor_id": repartidor,
        "resultado": resultado,
        "registrado_en": INICIO + timedelta(minutes=minuto),
        "foto": "nunca se lee",
    }


def base_falsa(con_entregas: bool = True) -> SimpleNamespace:
    lista = (
        [
            entrega(1, 1, 10, 0, "entregado"),
            entrega(2, 1, 10, 12, "fallido"),
            entrega(2, 1, 10, 40, "entregado"),
            entrega(3, 2, 11, 5, "entregado"),
            entrega(4, 2, 11, 20, "entregado"),
        ]
        if con_entregas
        else []
    )
    incidencias = [
        {"colonia_id": 100, "motivo": "Nadie en casa"},
        {"colonia_id": 100, "motivo": "Nadie en casa"},
        {"colonia_id": 200, "motivo": "Dirección incompleta"},
    ]
    return SimpleNamespace(eventos=ColeccionFalsa(lista), incidencias=ColeccionFalsa(incidencias))


def test_entregas_une_zona_y_repartidor_y_no_lee_de_mas():
    base = base_falsa()
    tabla = datos.entregas(base, ConexionFalsa())

    assert base.eventos.filtros == [{"tipo": "entrega"}]
    assert "foto" not in tabla.columns
    assert list(tabla["zona"]) == ["Centro", "Centro", "Centro", "Norte", "Norte"]
    assert list(tabla["repartidor"]) == ["rep1", "rep1", "rep1", "rep2", "rep2"]
    assert str(tabla["registrado_en"].dt.tz) == "UTC"


def test_entregas_sin_datos_regresa_tabla_vacia_con_columnas():
    conexion = ConexionFalsa()
    tabla = datos.entregas(base_falsa(con_entregas=False), conexion)

    assert tabla.empty
    assert list(tabla.columns) == ["zona", "paquete_id", "resultado", "repartidor", "registrado_en"]
    assert conexion.consultas == []  # sin entregas no hace falta preguntar a PostgreSQL


def test_incidencias_y_colonias():
    assert datos.incidencias(base_falsa()).shape == (3, 2)
    assert list(datos.colonias(ConexionFalsa())["colonia"]) == ["Centro (20000)", "Bosques (20120)"]


def test_paquetes_lee_la_consulta_por_dia():
    tabla = datos.paquetes(ConexionFalsa())
    assert list(tabla.columns) == ["fecha", "zona", "paquetes"]
    assert len(tabla) == 32


@pytest.mark.parametrize("indicador", list(reportes.INDICADORES))
def test_generar_cada_indicador_da_un_png(indicador):
    png = reportes.generar(indicador, base_falsa(), ConexionFalsa)
    assert png.startswith(b"\x89PNG")


def test_main_guarda_las_4_graficas_y_el_resumen(tmp_path, monkeypatch):
    monkeypatch.setattr(reportes, "MongoClient", lambda *_a, **_k: {"zonalia": base_falsa()})
    monkeypatch.setattr(reportes.psycopg, "connect", lambda *_a, **_k: ConexionFalsa())

    reportes.main(tmp_path / "analisis")

    carpeta = tmp_path / "analisis"
    assert sorted(p.name for p in carpeta.glob("*.png")) == [
        "1_paquetes_por_dia_y_zona.png",
        "2_primer_intento_por_zona.png",
        "3_minutos_por_entrega.png",
        "4_fallas_por_colonia.png",
    ]
    resumen = (carpeta / "resumen.md").read_text(encoding="utf-8")
    assert "Entregas analizadas: 5" in resumen
    assert "Nadie en casa" in resumen


def test_markdown_de_tabla_vacia_solo_trae_encabezado():
    assert reportes.markdown(pd.DataFrame(columns=["a", "b"])) == "| a | b |\n| --- | --- |"


def test_uri_mongo_escapa_la_contrasena(monkeypatch):
    monkeypatch.setenv("MONGO_USER", "zonalia")
    monkeypatch.setenv("MONGO_PASSWORD", "c@la:ve/1")
    monkeypatch.setenv("MONGO_HOST", "10.10.0.4")
    assert (
        eventos.uri_mongo() == "mongodb://zonalia:c%40la%3Ave%2F1@10.10.0.4:27017/?authSource=admin"
    )


def test_uri_mongo_sin_usuario(monkeypatch):
    monkeypatch.delenv("MONGO_USER", raising=False)
    monkeypatch.delenv("MONGO_HOST", raising=False)
    assert eventos.uri_mongo() == "mongodb://localhost:27017/?authSource=admin"


def test_registrar_evento_guarda_con_hora_y_si_mongo_falla_no_tumba(caplog):
    registro = eventos.RegistroEventosMongo("mongodb://localhost:1/")
    guardados: list[dict] = []
    registro._coleccion = SimpleNamespace(insert_one=guardados.append)

    assert registro.registrar({"tipo": "entrega", "paquete_id": 1}) is True
    assert guardados[0]["paquete_id"] == 1
    assert guardados[0]["registrado_en"].tzinfo is not None

    def caido(_documento):
        raise PyMongoError("sin conexión")

    registro._coleccion = SimpleNamespace(insert_one=caido)
    assert registro.registrar({"tipo": "entrega"}) is False
    assert "No se pudo guardar el evento" in caplog.text


@pytest.mark.parametrize("indicador", list(reportes.INDICADORES))
def test_generar_indicador_sin_eventos_ni_incidencias(indicador):
    """Los reportes deben generar un PNG aun sin entregas ni incidencias."""
    base = base_falsa(con_entregas=False)
    base.incidencias = ColeccionFalsa([])

    png = reportes.generar(indicador, base, ConexionFalsa)

    assert png.startswith(b"\x89PNG\r\n\x1a\n")
    assert len(png) > 5000
