"""Límite de intentos fallidos de inicio de sesión (#95)."""

from concurrent.futures import ThreadPoolExecutor
from threading import Event

import pytest
from fastapi.testclient import TestClient

from zonalia.api.auth import obtener_repositorio_usuarios
from zonalia.api.limite_intentos import LimiteIntentos, obtener_limite
from zonalia.api.main import app
from zonalia.api.seguridad import hashear_contrasena
from zonalia.datos.usuarios import UsuarioGuardado

HASH = hashear_contrasena("Clave-Correcta-1")


class Repositorio:
    def buscar_por_nombre(self, nombre: str) -> UsuarioGuardado | None:
        if nombre.startswith("super"):
            return UsuarioGuardado(1, nombre, HASH, "supervisor", True)
        return None


class Reloj:
    def __init__(self) -> None:
        self.ahora = 1000.0

    def __call__(self) -> float:
        return self.ahora


@pytest.fixture
def reloj() -> Reloj:
    return Reloj()


@pytest.fixture
def limite(reloj: Reloj) -> LimiteIntentos:
    return LimiteIntentos(maximo_por_usuario=5, maximo_por_ip=20, reloj=reloj)


@pytest.fixture
def cliente(limite: LimiteIntentos) -> TestClient:
    app.dependency_overrides[obtener_repositorio_usuarios] = Repositorio
    app.dependency_overrides[obtener_limite] = lambda: limite
    yield TestClient(app)
    app.dependency_overrides.clear()


def _login(cliente: TestClient, usuario: str, contrasena: str, ip: str = "10.10.0.9"):
    return cliente.post(
        "/auth/login",
        json={"nombre_usuario": usuario, "contrasena": contrasena},
        headers={"X-Real-IP": ip},
    )


def test_cinco_fallos_bloquean_aunque_luego_sea_correcta(cliente: TestClient) -> None:
    for _ in range(5):
        assert _login(cliente, "super1", "mala").status_code == 401
    r = _login(cliente, "super1", "Clave-Correcta-1")
    assert r.status_code == 429
    assert "Demasiados intentos" in r.json()["detail"]
    assert 0 < int(r.headers["Retry-After"]) <= 15 * 60


def test_el_bloqueo_se_quita_al_pasar_la_ventana(cliente: TestClient, reloj: Reloj) -> None:
    for _ in range(5):
        _login(cliente, "super1", "mala")
    reloj.ahora += 15 * 60 + 1
    assert _login(cliente, "super1", "Clave-Correcta-1").status_code == 200


def test_entrar_bien_reinicia_la_cuenta(cliente: TestClient) -> None:
    for _ in range(4):
        _login(cliente, "super1", "mala")
    assert _login(cliente, "super1", "Clave-Correcta-1").status_code == 200
    for _ in range(4):
        assert _login(cliente, "super1", "mala").status_code == 401


def test_el_bloqueo_es_por_usuario(cliente: TestClient) -> None:
    for _ in range(5):
        _login(cliente, "super1", "mala", ip="10.10.0.5")
    assert _login(cliente, "super2", "Clave-Correcta-1", ip="10.10.0.6").status_code == 200


def test_una_ip_que_prueba_muchas_cuentas_se_bloquea(cliente: TestClient) -> None:
    for i in range(20):
        assert _login(cliente, f"nadie{i}", "mala", ip="10.10.0.7").status_code == 401
    assert _login(cliente, "super1", "Clave-Correcta-1", ip="10.10.0.7").status_code == 429
    # Otra IP no está bloqueada.
    assert _login(cliente, "super1", "Clave-Correcta-1", ip="10.10.0.8").status_code == 200


def test_mayusculas_no_esquivan_el_limite(cliente: TestClient) -> None:
    for usuario in ("super1", "SUPER1", "Super1", "sUPER1", "SuPeR1"):
        _login(cliente, usuario, "mala")
    assert _login(cliente, "super1", "Clave-Correcta-1").status_code == 429


def _registrar_fallo(limite: LimiteIntentos, usuario: str, ip: str) -> None:
    with limite.reservar(usuario, ip) as intento:
        assert intento.reintentar_en == 0
        intento.fallo()


@pytest.mark.parametrize(("fallos_previos", "por_usuario"), [(4, True), (19, False)])
def test_reserva_concurrente_respeta_el_cupo(
    cliente: TestClient, limite: LimiteIntentos, fallos_previos: int, por_usuario: bool
) -> None:
    ip = "10.10.0.9"
    for numero in range(fallos_previos):
        _registrar_fallo(limite, "super1" if por_usuario else f"previo{numero}", ip)

    entro = Event()
    liberar = Event()

    class RepositorioEnEspera(Repositorio):
        def buscar_por_nombre(self, nombre: str) -> UsuarioGuardado | None:
            entro.set()
            assert liberar.wait(timeout=15)
            return super().buscar_por_nombre(nombre)

    app.dependency_overrides[obtener_repositorio_usuarios] = RepositorioEnEspera
    usuario_2 = "super1" if por_usuario else "super2"
    ip_2 = "10.10.0.10" if por_usuario else ip

    with ThreadPoolExecutor(max_workers=2) as hilos:
        primero = hilos.submit(_login, cliente, "super1", "mala", ip)
        try:
            assert entro.wait(timeout=5)
            segundo = hilos.submit(_login, cliente, usuario_2, "mala", ip_2)
            respuesta = segundo.result(timeout=5)
            assert respuesta.status_code == 429
            assert respuesta.headers["Retry-After"] == "1"
        finally:
            liberar.set()
        assert primero.result(timeout=5).status_code == 401

    respuesta = _login(cliente, usuario_2, "mala", ip_2)
    assert respuesta.status_code == 429
    assert respuesta.headers["Retry-After"] == "900"


def test_una_excepcion_libera_ambas_reservas(cliente: TestClient, reloj: Reloj) -> None:
    limite = LimiteIntentos(maximo_por_usuario=1, maximo_por_ip=1, reloj=reloj)
    app.dependency_overrides[obtener_limite] = lambda: limite

    class RepositorioInterrumpido:
        def buscar_por_nombre(self, nombre: str) -> UsuarioGuardado | None:
            raise RuntimeError("consulta interrumpida")

    app.dependency_overrides[obtener_repositorio_usuarios] = RepositorioInterrumpido
    with pytest.raises(RuntimeError, match="consulta interrumpida"):
        _login(cliente, "super1", "mala")
    assert limite._contadores == {}

    app.dependency_overrides[obtener_repositorio_usuarios] = Repositorio
    assert _login(cliente, "super1", "Clave-Correcta-1").status_code == 200


def test_un_exito_preserva_las_reservas_y_los_fallos_posteriores(reloj: Reloj) -> None:
    limite = LimiteIntentos(maximo_por_usuario=2, reloj=reloj)
    ip = "10.10.0.9"
    with limite.reservar("super1", ip) as pendiente:
        assert pendiente.reintentar_en == 0
        with limite.reservar("super1", ip) as exito:
            assert exito.reintentar_en == 0
            exito.exito()

        with limite.reservar("super1", ip) as otro:
            assert otro.reintentar_en == 0
            with limite.reservar("super1", ip) as rechazado:
                assert rechazado.reintentar_en == 1
        pendiente.fallo()

    _registrar_fallo(limite, "super1", ip)
    with limite.reservar("super1", ip) as rechazado:
        assert rechazado.reintentar_en == 900


def test_limpia_claves_expiradas_ajenas_y_conserva_reservas(reloj: Reloj) -> None:
    limite = LimiteIntentos(maximo_por_ip=1, ventana_segundos=120, reloj=reloj)
    _registrar_fallo(limite, "vencido", "10.10.0.1")
    with limite.reservar("pendiente", "10.10.0.2") as pendiente:
        assert pendiente.reintentar_en == 0
        reloj.ahora += 120
        with limite.reservar("nuevo", "10.10.0.3") as nuevo:
            assert nuevo.reintentar_en == 0
            assert "u:vencido" not in limite._contadores
            assert "ip:10.10.0.1" not in limite._contadores
        with limite.reservar("rechazado", "10.10.0.2") as rechazado:
            assert rechazado.reintentar_en == 1
        assert set(limite._contadores) == {"u:pendiente", "ip:10.10.0.2"}
    assert limite._contadores == {}


def test_login_correcto_conserva_los_fallos_de_la_ip(cliente: TestClient, reloj: Reloj) -> None:
    limite = LimiteIntentos(maximo_por_ip=2, reloj=reloj)
    app.dependency_overrides[obtener_limite] = lambda: limite
    assert _login(cliente, "super1", "mala").status_code == 401
    assert _login(cliente, "super1", "Clave-Correcta-1").status_code == 200
    assert _login(cliente, "super2", "mala").status_code == 401
    assert _login(cliente, "super3", "Clave-Correcta-1").status_code == 429


def test_retry_after_y_bloqueo_antes_de_consultar_tras_cinco_fallos(
    cliente: TestClient, reloj: Reloj, monkeypatch: pytest.MonkeyPatch
) -> None:
    for _ in range(5):
        assert _login(cliente, "super1", "mala").status_code == 401

    def consulta_inesperada(self, nombre):
        pytest.fail("El intento bloqueado llegó al repositorio")

    with monkeypatch.context() as bloqueado:
        bloqueado.setattr(Repositorio, "buscar_por_nombre", consulta_inesperada)
        respuesta = _login(cliente, "super1", "Clave-Correcta-1")
        assert respuesta.status_code == 429
        assert respuesta.headers["Retry-After"] == "900"
        reloj.ahora += 899.25
        respuesta = _login(cliente, "super1", "Clave-Correcta-1")
        assert respuesta.status_code == 429
        assert respuesta.headers["Retry-After"] == "1"

    reloj.ahora += 0.75
    assert _login(cliente, "super1", "Clave-Correcta-1").status_code == 200
