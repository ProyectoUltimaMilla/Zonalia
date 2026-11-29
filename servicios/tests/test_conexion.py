"""Pruebas de cómo la API arma su conexión a PostgreSQL (#33)."""

from zonalia.datos.usuarios import conninfo_desde_entorno, opciones_llave


def test_sin_llave_no_manda_opciones(monkeypatch):
    monkeypatch.delenv("LLAVE_CIFRADO_DESTINATARIO", raising=False)
    assert opciones_llave() is None
    assert "options" not in conninfo_desde_entorno()


def test_la_llave_viaja_como_variable_de_sesion(monkeypatch):
    monkeypatch.setenv("LLAVE_CIFRADO_DESTINATARIO", "x" * 40)
    assert opciones_llave() == "-c zonalia.llave_cifrado=" + "x" * 40
    assert "zonalia.llave_cifrado" in conninfo_desde_entorno()
