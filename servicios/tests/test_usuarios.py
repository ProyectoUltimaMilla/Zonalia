"""Pruebas de gestión de usuarios y repartidores (#28): permisos por rol, validaciones y
que la baja desactiva en lugar de borrar. No necesitan base de datos."""

from datetime import date

import psycopg
import pytest
from fastapi.testclient import TestClient

from zonalia.api.fechas import hoy
from zonalia.api.main import app
from zonalia.api.seguridad import crear_token, verificar_contrasena
from zonalia.api.usuarios import obtener_repositorio_gestion
from zonalia.datos.gestion_usuarios import (
    RepartidorConCarga,
    RepositorioGestionUsuarios,
    Usuario,
)
from zonalia.dominio.errores import UsuarioDuplicadoError, UsuarioNoEncontradoError


class RepositorioFalso:
    def __init__(self) -> None:
        self.usuarios = {1: Usuario(1, "admin", "Administración", "admin", True)}
        self.ultimo_hash = ""
        self.fecha_pedida: date | None = None

    def listar(self):
        return list(self.usuarios.values())

    def crear(self, nombre_usuario, nombre_completo, hash_contrasena, rol, zona_id, capacidad):
        if any(u.nombre_usuario == nombre_usuario for u in self.usuarios.values()):
            raise UsuarioDuplicadoError(f"Ya existe el usuario {nombre_usuario}")
        self.ultimo_hash = hash_contrasena
        nuevo = Usuario(
            len(self.usuarios) + 1, nombre_usuario, nombre_completo, rol, True, zona_id, capacidad
        )
        self.usuarios[nuevo.usuario_id] = nuevo
        return nuevo

    def actualizar(self, usuario_id, cambios):
        if usuario_id not in self.usuarios:
            raise UsuarioNoEncontradoError(f"El usuario {usuario_id} no existe")
        actual = self.usuarios[usuario_id].__dict__ | {
            k: v for k, v in cambios.items() if k != "hash_contrasena"
        }
        self.usuarios[usuario_id] = Usuario(**actual)
        return self.usuarios[usuario_id]

    def repartidores(self, zona_id, fecha):
        self.fecha_pedida = fecha
        return [RepartidorConCarga(5, "Repartidor Uno", 1, 60, 12)]


@pytest.fixture
def repositorio():
    falso = RepositorioFalso()
    app.dependency_overrides[obtener_repositorio_gestion] = lambda: falso
    yield falso
    app.dependency_overrides.clear()


@pytest.fixture
def cliente(repositorio):
    return TestClient(app)


def encabezado(rol: str, usuario_id: int = 1) -> dict[str, str]:
    return {"Authorization": f"Bearer {crear_token(usuario_id, 'demo', rol)}"}


NUEVO_REPARTIDOR = {
    "nombre_usuario": "rep99",
    "nombre_completo": "Repartidor Nuevo",
    "contrasena": "Clave-Larga-99",
    "rol": "repartidor",
    "zona_id": 2,
}


@pytest.mark.parametrize("rol", ["supervisor", "repartidor"])
def test_solo_admin_gestiona_usuarios(cliente, rol):
    assert cliente.get("/usuarios", headers=encabezado(rol)).status_code == 403
    assert (
        cliente.post("/usuarios", json=NUEVO_REPARTIDOR, headers=encabezado(rol)).status_code == 403
    )
    assert (
        cliente.patch("/usuarios/1", json={"activo": False}, headers=encabezado(rol)).status_code
        == 403
    )
    assert cliente.get("/usuarios").status_code == 401


def test_alta_de_repartidor_guarda_hash_y_capacidad(cliente, repositorio):
    respuesta = cliente.post("/usuarios", json=NUEVO_REPARTIDOR, headers=encabezado("admin"))
    assert respuesta.status_code == 201
    assert respuesta.json()["capacidad_diaria"] == 60  # capacidad por omisión
    assert repositorio.ultimo_hash.startswith("$argon2")
    assert verificar_contrasena(repositorio.ultimo_hash, "Clave-Larga-99")
    assert "contrasena" not in respuesta.json() and "hash_contrasena" not in respuesta.json()


def test_alta_repetida_da_409(cliente):
    cliente.post("/usuarios", json=NUEVO_REPARTIDOR, headers=encabezado("admin"))
    respuesta = cliente.post("/usuarios", json=NUEVO_REPARTIDOR, headers=encabezado("admin"))
    assert respuesta.status_code == 409


@pytest.mark.parametrize(
    "cambio",
    [
        {"contrasena": "corta"},
        {"nombre_usuario": "Con Espacios"},
        {"rol": "dueño"},
        {"zona_id": None},
        {"capacidad_diaria": 0},
    ],
)
def test_validaciones_del_alta(cliente, cambio):
    datos = NUEVO_REPARTIDOR | cambio
    assert cliente.post("/usuarios", json=datos, headers=encabezado("admin")).status_code == 422


def test_baja_desactiva_y_no_hay_delete(cliente, repositorio):
    cliente.post("/usuarios", json=NUEVO_REPARTIDOR, headers=encabezado("admin"))
    respuesta = cliente.patch("/usuarios/2", json={"activo": False}, headers=encabezado("admin"))
    assert respuesta.status_code == 200
    assert respuesta.json()["activo"] is False
    assert 2 in repositorio.usuarios  # sigue existiendo
    assert cliente.delete("/usuarios/2", headers=encabezado("admin")).status_code == 405


def test_admin_no_se_desactiva_a_si_mismo(cliente):
    respuesta = cliente.patch("/usuarios/1", json={"activo": False}, headers=encabezado("admin", 1))
    assert respuesta.status_code == 409


def test_cambiar_usuario_que_no_existe_da_404(cliente):
    respuesta = cliente.patch(
        "/usuarios/77", json={"nombre_completo": "Nadie Nadie"}, headers=encabezado("admin")
    )
    assert respuesta.status_code == 404


def test_supervisor_ve_repartidores_con_carga_de_hoy(cliente, repositorio):
    assert cliente.get("/repartidores", headers=encabezado("repartidor")).status_code == 403
    respuesta = cliente.get("/repartidores?zona_id=1", headers=encabezado("supervisor"))
    assert respuesta.status_code == 200
    assert respuesta.json()[0]["carga_del_dia"] == 12
    assert repositorio.fecha_pedida == hoy()


class ConexionFalsa:
    """Imita una conexión de psycopg: devuelve filas en el orden en que se piden."""

    def __init__(self, filas: list, error: Exception | None = None) -> None:
        self.filas = filas
        self.error = error
        self.consultas: list[str] = []

    def __enter__(self):
        return self

    def __exit__(self, *args):
        return None

    def execute(self, consulta, parametros=None):
        self.consultas.append(str(consulta))
        if self.error and "INSERT INTO usuario" in str(consulta):
            raise self.error
        return self

    def fetchone(self):
        return self.filas.pop(0)

    def fetchall(self):
        return self.filas


def test_repositorio_crea_repartidor_en_dos_tablas():
    fila = (9, "rep9", "Rep Nueve", "repartidor", True, 3, 60)
    conexion = ConexionFalsa([(9,), fila])
    usuario = RepositorioGestionUsuarios(lambda: conexion).crear(
        "rep9", "Rep Nueve", "$argon2id$x", "repartidor", 3, 60
    )
    assert usuario.zona_id == 3
    assert any("INSERT INTO repartidor" in c for c in conexion.consultas)


def test_repositorio_traduce_duplicado_y_no_encontrado():
    duplicado = ConexionFalsa([], psycopg.errors.UniqueViolation("duplicado"))
    with pytest.raises(UsuarioDuplicadoError):
        RepositorioGestionUsuarios(lambda: duplicado).crear("a", "b", "h", "admin", None, None)
    with pytest.raises(UsuarioNoEncontradoError):
        RepositorioGestionUsuarios(lambda: ConexionFalsa([None])).obtener(5)


def test_repositorio_actualiza_solo_columnas_permitidas():
    fila = (9, "rep9", "Rep Nueve", "repartidor", False, 3, 40)
    conexion = ConexionFalsa([fila, fila])
    RepositorioGestionUsuarios(lambda: conexion).actualizar(
        9, {"activo": False, "capacidad_diaria": 40, "rol": "admin"}
    )
    cambios = [c for c in conexion.consultas if c.startswith("Composed") or "UPDATE" in c]
    assert len(cambios) == 2  # activo y capacidad; rol se ignora
