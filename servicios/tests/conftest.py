"""Variables de entorno de prueba. Se cargan antes de importar la API."""

import os

os.environ.setdefault("JWT_SECRETO", "secreto-solo-para-pruebas-de-32-caracteres-o-mas")
os.environ.setdefault("JWT_MINUTOS_EXPIRACION", "60")
os.environ.setdefault("CORS_ORIGENES", "https://zonalia.local")

import pytest  # noqa: E402  (las variables de arriba van antes de importar la API)

from zonalia.api import limite_intentos, seguridad  # noqa: E402


@pytest.fixture(autouse=True)
def cuentas_activas(monkeypatch: pytest.MonkeyPatch) -> None:
    """Sin base de datos, la cuenta de cualquier token se da por activa (#96).

    Las pruebas de test_cuenta_desactivada.py lo cambian para simular una baja.
    """
    monkeypatch.setattr(seguridad, "cuenta_activa", lambda _usuario_id: True)


@pytest.fixture(autouse=True)
def limite_nuevo(monkeypatch: pytest.MonkeyPatch) -> None:
    """Cada prueba empieza sin intentos fallidos contados (#95)."""
    monkeypatch.setattr(limite_intentos, "_limite", limite_intentos.LimiteIntentos())
