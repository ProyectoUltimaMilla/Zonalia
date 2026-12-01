"""Limpieza de datos personales (#104)."""

import json
import os
from datetime import UTC, datetime, timedelta

import psycopg
import pytest

from zonalia.datos.usuarios import conninfo_desde_entorno
from zonalia.limpieza import __main__ as limpieza
from zonalia.limpieza.tareas import anonimizar_destinatarios, recortar_bitacora

AHORA = datetime(2026, 12, 1, 12, 0, tzinfo=UTC)


def linea(dias_atras: int, ruta: str = "/zonas") -> str:
    hora = (AHORA - timedelta(days=dias_atras)).isoformat(timespec="seconds")
    return json.dumps({"hora": hora, "evento": "peticion", "ruta": ruta}) + "\n"


def test_recortar_quita_lo_de_mas_de_12_meses(tmp_path):
    archivo = tmp_path / "accesos.jsonl"
    archivo.write_text(linea(400) + linea(366) + linea(364) + linea(1), encoding="utf-8")

    quitadas, conservadas = recortar_bitacora(archivo, 365, AHORA)

    assert (quitadas, conservadas) == (2, 2)
    assert archivo.read_text(encoding="utf-8") == linea(364) + linea(1)


def test_recortar_conserva_lo_que_no_entiende(tmp_path):
    archivo = tmp_path / "accesos.jsonl"
    archivo.write_text("no es json\n" + '{"sin": "hora"}\n' + linea(500), encoding="utf-8")

    assert recortar_bitacora(archivo, 365, AHORA) == (1, 2)
    assert "no es json" in archivo.read_text(encoding="utf-8")


def test_recortar_sin_archivo_no_falla(tmp_path):
    assert recortar_bitacora(tmp_path / "no-existe.jsonl", 365, AHORA) == (0, 0)


def test_recortar_no_deja_temporales(tmp_path):
    archivo = tmp_path / "accesos.jsonl"
    archivo.write_text(linea(400), encoding="utf-8")
    recortar_bitacora(archivo, 365, AHORA)
    assert [p.name for p in tmp_path.iterdir()] == ["accesos.jsonl"]


class ConexionFalsa:
    def __init__(self, resultado: int) -> None:
        self.resultado = resultado
        self.consultas: list[tuple] = []

    def __enter__(self):
        return self

    def __exit__(self, *_):
        return False

    def execute(self, consulta, parametros):
        self.consultas.append((consulta, parametros))
        return self

    def fetchone(self):
        return (self.resultado,)


def test_anonimizar_llama_a_la_funcion_con_parametro():
    conexion = ConexionFalsa(42)
    assert anonimizar_destinatarios(lambda: conexion, 30) == 42
    # El número de días va como parámetro, nunca pegado en el texto del SQL (#37).
    assert conexion.consultas == [("SELECT anonimizar_destinatarios(%s)", (30,))]


def test_limpiar_sigue_si_la_base_no_responde(monkeypatch, tmp_path, caplog):
    def sin_base(*_args, **_kwargs):
        raise psycopg.OperationalError("sin conexión")

    archivo = tmp_path / "accesos.jsonl"
    archivo.write_text(linea(0), encoding="utf-8")
    monkeypatch.setattr(limpieza, "anonimizar_destinatarios", sin_base)
    monkeypatch.setenv("BITACORA_ACCESOS_RUTA", str(archivo))
    caplog.set_level("INFO", logger="zonalia.limpieza")

    limpieza.limpiar()

    assert "No se pudo anonimizar" in caplog.text
    assert "1 conservadas" in caplog.text


con_bd = pytest.mark.skipif(
    os.environ.get("ZONALIA_PRUEBA_BD") != "1",
    reason="Necesita la base levantada (ZONALIA_PRUEBA_BD=1); ver docs/seguridad/limpieza.md",
)


@con_bd
def test_bd_real_anonimiza_y_no_repite():
    """Contra la base cargada, dentro de una transacción que se deshace al final."""
    with psycopg.connect(conninfo_desde_entorno()) as conexion:
        try:
            primera = conexion.execute("SELECT anonimizar_destinatarios(30)").fetchone()[0]
            segunda = conexion.execute("SELECT anonimizar_destinatarios(30)").fetchone()[0]
            restos = conexion.execute(
                "SELECT count(*) FROM destinatario WHERE anonimizado_en IS NOT NULL "
                "AND (telefono IS NOT NULL OR referencias IS NOT NULL "
                "OR nombre <> 'Anonimizado')"
            ).fetchone()[0]
        finally:
            conexion.rollback()
    assert primera > 0
    assert segunda == 0
    assert restos == 0
