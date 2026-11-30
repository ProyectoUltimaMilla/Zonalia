"""Pruebas del ETL a MongoDB (#29) con una base y una conexión falsas."""

from datetime import UTC, date, datetime
from decimal import Decimal

from zonalia.analisis import etl

AYER = datetime(2026, 11, 28, 15, 30, tzinfo=UTC)


class ColeccionFalsa:
    def __init__(self) -> None:
        self.documentos: list[dict] = []
        self.indices: list = []

    def create_index(self, llaves, **opciones):
        self.indices.append((llaves, opciones))

    def delete_many(self, filtro):
        if not filtro:
            self.documentos = []
        else:
            self.documentos = [
                d for d in self.documentos if not all(d.get(k) == v for k, v in filtro.items())
            ]

    def insert_many(self, lote, ordered=True):
        self.documentos.extend(lote)

    def distinct(self, campo, filtro):
        return [
            d[campo]
            for d in self.documentos
            if d.get("tipo") == "entrega" and d.get("origen") != etl.ORIGEN
        ]


class BaseFalsa(dict):
    def __missing__(self, nombre):
        self[nombre] = ColeccionFalsa()
        return self[nombre]

    def __getattr__(self, nombre):
        return self[nombre]


class CursorFalso:
    def __init__(self, filas):
        self.filas, self.itersize = filas, None

    def __enter__(self):
        return self

    def __exit__(self, *args):
        return None

    def execute(self, consulta):
        self.consulta = consulta

    def __iter__(self):
        return iter(self.filas)


class ConexionFalsa:
    def __init__(self, por_consulta):
        self.por_consulta = por_consulta

    def __enter__(self):
        return self

    def __exit__(self, *args):
        return None

    def cursor(self, name):
        conexion = self

        class Cursor(CursorFalso):
            def execute(self, consulta):
                self.filas = conexion.por_consulta[consulta]

        return Cursor([])


HISTORIAL = [(1, 10, None, "recibido", None, AYER), (1, 10, "recibido", "asignado", 2, AYER)]
ENTREGAS = [
    (500, 1, 10, 9001, 5, "entregado", None, Decimal("21.88"), Decimal("-102.29"), AYER),
    (501, 1, 11, 9002, 5, "fallido", "Nadie en casa", None, None, AYER),
]
ANALISIS = [(date(2026, 11, 28), 1, 2, 1, 1)]


def conexion():
    return ConexionFalsa(
        {etl.SQL_HISTORIAL: HISTORIAL, etl.SQL_ENTREGAS: ENTREGAS, etl.SQL_ANALISIS: ANALISIS}
    )


def test_carga_las_cuatro_colecciones():
    base = BaseFalsa()
    cuentas = etl.cargar(base, conexion)
    assert cuentas == {"eventos": 4, "ubicaciones": 1, "incidencias": 1, "analisis": 1}
    ubicacion = base.ubicaciones.documentos[0]["punto"]
    assert ubicacion == {"type": "Point", "coordinates": [-102.29, 21.88]}  # [lon, lat]
    assert base.incidencias.documentos[0]["motivo"] == "Nadie en casa"
    assert base.analisis.documentos[0]["tasa_fallo"] == 0.5


def test_correrlo_dos_veces_no_duplica():
    base = BaseFalsa()
    etl.cargar(base, conexion)
    etl.cargar(base, conexion)
    assert len(base.eventos.documentos) == 4
    assert len(base.analisis.documentos) == 1


def test_no_toca_ni_repite_lo_que_anoto_la_api():
    base = BaseFalsa()
    en_vivo = {"tipo": "entrega", "entrega_id": 500, "registrado_en": AYER}  # sin origen
    base.eventos.documentos.append(en_vivo)
    etl.cargar(base, conexion)
    entregas = [d for d in base.eventos.documentos if d["tipo"] == "entrega"]
    assert sorted(d["entrega_id"] for d in entregas) == [500, 501]
    assert en_vivo in base.eventos.documentos


def test_indices():
    base = BaseFalsa()
    etl.preparar(base)
    nombres = [o.get("name") for _, o in base.eventos.indices]
    assert "eventos_por_paquete" in nombres and "una_vez_por_entrega" in nombres
    assert base.ubicaciones.indices[0][0] == [("punto", "2dsphere")]
    assert base.analisis.indices[0][1] == {"unique": True}


def test_lotes_y_fechas():
    assert [len(lote) for lote in etl.en_lotes(range(12), 5)] == [5, 5, 2]
    sin_zona = datetime(2026, 11, 28, 15, 30)
    assert etl.con_zona(sin_zona).tzinfo is UTC
    assert etl.punto(None, Decimal("1")) is None
    assert etl.indicador((date(2026, 11, 28), 2, 0, 0, 0))["tasa_fallo"] == 0.0
