"""Pruebas de cómo la API arma su conexión a PostgreSQL (#33)."""

from psycopg.conninfo import conninfo_to_dict

from zonalia.datos.usuarios import conninfo_desde_entorno, opciones_llave


def test_sin_llave_no_manda_opciones(monkeypatch):
    monkeypatch.delenv("LLAVE_CIFRADO_DESTINATARIO", raising=False)
    assert opciones_llave() is None
    assert "options" not in conninfo_desde_entorno()


def test_la_llave_viaja_como_variable_de_sesion(monkeypatch):
    monkeypatch.setenv("LLAVE_CIFRADO_DESTINATARIO", "x" * 40)
    assert opciones_llave() == "-c zonalia.llave_cifrado=" + "x" * 40
    assert "zonalia.llave_cifrado" in conninfo_desde_entorno()


def test_la_api_prueba_n2_y_n3_y_elige_el_que_escribe(monkeypatch):
    monkeypatch.setenv("POSTGRES_HOSTS", "100.64.0.2, 100.64.0.3")
    datos = conninfo_to_dict(conninfo_desde_entorno())
    assert datos["host"] == "100.64.0.2,100.64.0.3"
    assert datos["target_session_attrs"] == "read-write"
    assert datos["connect_timeout"] == "10"
