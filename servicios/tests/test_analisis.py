"""Pruebas del análisis (#36): el cálculo de cada indicador, las gráficas y GET /reportes."""

from datetime import date

import pandas as pd
import pytest
from fastapi.testclient import TestClient

from zonalia.analisis import graficas
from zonalia.analisis import indicadores as calc
from zonalia.analisis.reportes import markdown
from zonalia.api import reportes
from zonalia.api.main import app
from zonalia.api.seguridad import crear_token

PNG = b"\x89PNG\r\n\x1a\n"


def hora(texto: str) -> pd.Timestamp:
    return pd.Timestamp(texto, tz="UTC")


def test_paquetes_por_dia_suma_por_zona_y_quita_el_dia_incompleto():
    paquetes = pd.DataFrame(
        [
            (date(2026, 10, 20), "Centro", 60),
            (date(2026, 10, 20), "Norte", 140),
            (date(2026, 10, 21), "Centro", 70),
            (date(2026, 10, 21), "Norte", 130),
            (date(2026, 10, 22), "Centro", 10),
            (date(2026, 10, 22), "Norte", 20),
        ],
        columns=["fecha", "zona", "paquetes"],
    )
    tabla = calc.paquetes_por_dia_y_zona(paquetes)
    assert list(tabla.index) == [date(2026, 10, 20), date(2026, 10, 21)]  # el 22 está a medias
    assert tabla.loc[date(2026, 10, 21)].to_dict() == {"Centro": 70, "Norte": 130}
    assert len(calc.paquetes_por_dia_y_zona(paquetes, dias=1)) == 1


def test_primer_intento_solo_cuenta_el_primer_intento():
    entregas = pd.DataFrame(
        [
            ("Centro", 1, "fallido", hora("2026-11-01 10:00")),
            ("Centro", 1, "entregado", hora("2026-11-02 10:00")),  # segundo intento: no cuenta
            ("Centro", 2, "entregado", hora("2026-11-01 11:00")),
            ("Norte", 3, "entregado", hora("2026-11-01 11:00")),
        ],
        columns=["zona", "paquete_id", "resultado", "registrado_en"],
    )
    assert calc.primer_intento_por_zona(entregas).to_dict() == {"Centro": 50.0, "Norte": 100.0}


def test_minutos_por_entrega_deja_fuera_huecos_largos_y_cambios_de_dia():
    entregas = pd.DataFrame(
        {
            "repartidor": ["rep01"] * 5,
            "registrado_en": [
                hora("2026-11-02 16:00"),
                hora("2026-11-02 16:10"),
                hora("2026-11-02 16:30"),
                hora("2026-11-02 20:30"),  # 4 horas después (comida): no cuenta
                hora("2026-11-03 16:00"),  # otro día: no cuenta como hueco
            ],
        }
    )
    assert calc.minutos_por_entrega(entregas).to_dict() == {"rep01": 15.0}  # (10 + 20) / 2


def test_fallas_por_colonia_ordena_y_da_el_motivo_mas_comun():
    incidencias = pd.DataFrame(
        {"colonia_id": [1, 1, 1, 2], "motivo": ["Nadie", "Nadie", "Rechazo", "Rechazo"]}
    )
    colonias = pd.DataFrame(
        {
            "colonia_id": [1, 2],
            "colonia": ["Centro (20000)", "Bosques (20120)"],
            "zona": ["Centro", "Sur"],
        }
    )
    tabla = calc.fallas_por_colonia(incidencias, colonias, cuantas=1)
    assert tabla.to_dict("records") == [
        {
            "colonia_id": 1,
            "fallas": 3,
            "motivo_principal": "Nadie",
            "colonia": "Centro (20000)",
            "zona": "Centro",
        }
    ]


def test_las_cuatro_graficas_son_png():
    tabla = pd.DataFrame(
        {"Centro": [5, 6], "Norte": [7, 8]}, index=[date(2026, 10, 20), date(2026, 10, 21)]
    )
    tasa = pd.Series({"Centro": 88.0, "Norte": 90.0})
    fallas = pd.DataFrame(
        {"colonia": ["A"], "fallas": [3], "motivo_principal": ["Nadie"], "zona": ["Centro"]}
    )
    for png in (
        graficas.grafica_paquetes_por_dia(tabla),
        graficas.grafica_primer_intento(tasa),
        graficas.grafica_minutos_por_entrega(pd.Series({"rep01": 12.0})),
        graficas.grafica_fallas_por_colonia(fallas),
    ):
        assert png.startswith(PNG) and len(png) > 5000


def test_markdown():
    assert markdown(pd.DataFrame({"a": [1], "b": ["x"]})) == "| a | b |\n| --- | --- |\n| 1 | x |"


@pytest.fixture
def cliente():
    reportes._memoria.clear()
    llamadas: list[str] = []

    def calculo(indicador):
        llamadas.append(indicador)
        return PNG + b"grafica"

    app.dependency_overrides[reportes.obtener_calculo] = lambda: calculo
    yield TestClient(app), llamadas
    app.dependency_overrides.clear()


def encabezado(rol):
    return {"Authorization": f"Bearer {crear_token(2, 'u', rol)}"}


def test_endpoint_regresa_png_y_lo_guarda_10_minutos(cliente):
    cliente_http, llamadas = cliente
    for _ in range(2):
        respuesta = cliente_http.get(
            "/reportes/fallas-por-colonia", headers=encabezado("supervisor")
        )
        assert respuesta.status_code == 200
        assert respuesta.headers["content-type"] == "image/png"
        assert respuesta.content.startswith(PNG)
    assert llamadas == ["fallas-por-colonia"]  # la segunda vez salió de memoria


def test_endpoint_indicador_desconocido_y_roles(cliente):
    cliente_http, _ = cliente
    assert cliente_http.get("/reportes/otra-cosa", headers=encabezado("admin")).status_code == 422
    assert (
        cliente_http.get("/reportes/primer-intento", headers=encabezado("repartidor")).status_code
        == 403
    )
