"""Pruebas de los importadores de manifiesto (#22) con un manifiesto sucio de ejemplo.

tests/datos/manifiesto_sucio.csv (y su copia .json) tiene 10 filas ficticias:
4 buenas (con espacios, mayúsculas o sin acentos), 5 con errores y 1 guía repetida.
"""

from pathlib import Path

import pytest

from zonalia.datos.importadores import (
    ImportadorCSV,
    ImportadorJSON,
    ManifiestoInvalidoError,
    cargar_catalogo,
    importador_para,
)
from zonalia.dominio.clasificador import Clasificador

DATOS = Path(__file__).parent / "datos"
CATALOGO = Path(__file__).resolve().parents[2] / "db" / "catalogos" / "colonias_ags.csv"


@pytest.fixture(scope="module")
def clasificador() -> Clasificador:
    return Clasificador(cargar_catalogo(CATALOGO))


@pytest.mark.parametrize("importador", [ImportadorCSV, ImportadorJSON])
def test_cuenta_aceptados_rechazados_y_duplicados(clasificador, importador):
    extension = ".csv" if importador is ImportadorCSV else ".json"
    resultado = importador(clasificador).importar(DATOS / f"manifiesto_sucio{extension}")
    assert resultado.resumen == {"aceptados": 4, "rechazados": 6, "duplicados": 1}


def test_limpia_y_encuentra_la_zona(clasificador):
    aceptados = ImportadorCSV(clasificador).importar(DATOS / "manifiesto_sucio.csv").aceptados
    # La colonia queda con el nombre oficial del catálogo, sin espacios de más.
    assert list(aceptados["colonia"]) == [
        "Aguascalientes Centro",
        "Colinas del Río",
        "Olivares Santana",
        "Buenos Aires",
    ]
    assert list(aceptados["zona_id"]) == [1, 5, 5, 1]
    assert aceptados["colonia_id"].dtype == "int64"


def test_motivo_de_cada_rechazo(clasificador):
    rechazados = ImportadorCSV(clasificador).importar(DATOS / "manifiesto_sucio.csv").rechazados
    motivos = dict(zip(rechazados["guia"], rechazados["motivo"], strict=True))
    assert "Código postal inválido" in motivos["JT9900000005"]
    assert "no está en el CP 99999" in motivos["JT9900000006"]
    assert "no está en el CP 20010" in motivos["JT9900000007"]
    assert motivos["JT9900000008"] == "Falta destinatario"
    assert motivos["JT9900000009"] == "Peso inválido"
    assert motivos["JT9900000002"] == "Guía duplicada"


def test_reporte_de_rechazados(clasificador, tmp_path):
    resultado = ImportadorCSV(clasificador).importar(DATOS / "manifiesto_sucio.csv")
    reporte = tmp_path / "reportes" / "rechazados.csv"
    resultado.escribir_rechazados(reporte)
    lineas = reporte.read_text(encoding="utf-8").splitlines()
    assert lineas[0].endswith(",motivo")
    assert len(lineas) == 1 + 6


def test_elige_importador_por_extension(clasificador):
    assert isinstance(importador_para(Path("a.CSV"), clasificador), ImportadorCSV)
    assert isinstance(importador_para(Path("a.json"), clasificador), ImportadorJSON)
    with pytest.raises(ManifiestoInvalidoError):
        importador_para(Path("a.xlsx"), clasificador)


def test_archivos_malos(clasificador, tmp_path):
    sin_columnas = tmp_path / "corto.csv"
    sin_columnas.write_text("guia,colonia\nJT1,Centro\n", encoding="utf-8")
    with pytest.raises(ManifiestoInvalidoError, match="Faltan columnas"):
        ImportadorCSV(clasificador).importar(sin_columnas)
    no_lista = tmp_path / "objeto.json"
    no_lista.write_text('{"guia": "JT1"}', encoding="utf-8")
    with pytest.raises(ManifiestoInvalidoError, match="lista"):
        ImportadorJSON(clasificador).importar(no_lista)
    roto = tmp_path / "roto.json"
    roto.write_text("[{", encoding="utf-8")
    with pytest.raises(ManifiestoInvalidoError):
        ImportadorJSON(clasificador).importar(roto)
    with pytest.raises(ManifiestoInvalidoError):
        ImportadorCSV(clasificador).importar(tmp_path / "no-existe.csv")


def test_manifiesto_del_generador(clasificador):
    """Un manifiesto limpio del generador (#15) pasa completo, si ya lo generaste."""
    salida = Path(__file__).resolve().parents[1] / "salida" / "manifiestos"
    archivo = salida / "jt_2026-06-01.csv"
    if not archivo.exists():
        pytest.skip("Corre antes python -m zonalia.generador")
    resultado = ImportadorCSV(clasificador).importar(archivo)
    assert resultado.resumen["rechazados"] == 0
