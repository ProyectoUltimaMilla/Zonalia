"""Pruebas de la confirmación de entregas (#27): entrega válida, firma alterada detectada,
la misma confirmación dos veces se guarda una vez y un repartidor no confirma paquetes
ajenos. La base y MongoDB se reemplazan por objetos en memoria; la firma Ed25519 es real."""

from datetime import UTC, datetime
from uuid import uuid4

import pytest
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
from fastapi.testclient import TestClient

from zonalia.api import firma
from zonalia.api.entregas import (
    obtener_registro_eventos,
    obtener_repositorio_entregas,
)
from zonalia.api.main import app
from zonalia.api.seguridad import crear_token
from zonalia.datos.entregas import EntregaGuardada, ParadaRuta, RepositorioEntregas
from zonalia.dominio.errores import PaqueteAjenoError, TransicionInvalidaError

JPEG = b"\xff\xd8\xff\xe0" + b"foto de prueba" * 50
PNG = b"\x89PNG\r\n\x1a\n" + b"otra foto" * 50


class RepositorioFalso:
    """Ruta de hoy del repartidor 7: el paquete 100 de la zona 2."""

    def __init__(self) -> None:
        self.por_clave: dict = {}
        self.guardadas: dict[int, EntregaGuardada] = {}
        self.estado = "en_ruta"

    def mi_ruta(self, repartidor_id, fecha):
        return [
            ParadaRuta(
                1,
                2,
                100,
                "JT1",
                self.estado,
                "Bosques",
                "20120",
                "Ana",
                "4491234567",
                "Calle 1 #2",
                None,
            )
        ]

    def iniciar_ruta(self, repartidor_id, fecha):
        return 3

    def registrar(self, entrega, repartidor_id, fecha):
        if entrega.clave_idempotencia in self.por_clave:
            return self.por_clave[entrega.clave_idempotencia], True
        if repartidor_id != 7 or entrega.paquete_id != 100:
            raise PaqueteAjenoError(f"El paquete {entrega.paquete_id} no está en tu ruta de hoy")
        if self.estado != "en_ruta":
            raise TransicionInvalidaError("Cambio de estado no permitido")
        self.estado = entrega.resultado
        guardada = EntregaGuardada(
            len(self.guardadas) + 1,
            entrega.zona_id,
            entrega.paquete_id,
            entrega.resultado,
            datetime.now(UTC),
            entrega.foto_ruta,
            entrega.foto_sha256,
            entrega.firma_ed25519,
        )
        self.guardadas[guardada.entrega_id] = guardada
        self.por_clave[entrega.clave_idempotencia] = guardada
        return guardada, False

    def obtener(self, entrega_id):
        return self.guardadas.get(entrega_id)


class EventosFalsos:
    def __init__(self) -> None:
        self.eventos: list[dict] = []

    def registrar(self, evento):
        self.eventos.append(evento)
        return True


@pytest.fixture
def entorno(tmp_path, monkeypatch):
    llave = tmp_path / "firma.pem"
    llave.write_bytes(
        Ed25519PrivateKey.generate().private_bytes(
            serialization.Encoding.PEM,
            serialization.PrivateFormat.PKCS8,
            serialization.NoEncryption(),
        )
    )
    monkeypatch.setenv("RUTA_LLAVE_PRIVADA_FIRMA", str(llave))
    monkeypatch.setenv("EVIDENCIAS_RUTA", str(tmp_path / "evidencias"))
    firma.llave_privada.cache_clear()
    repositorio, eventos = RepositorioFalso(), EventosFalsos()
    app.dependency_overrides[obtener_repositorio_entregas] = lambda: repositorio
    app.dependency_overrides[obtener_registro_eventos] = lambda: eventos
    yield TestClient(app), repositorio, eventos, tmp_path / "evidencias"
    app.dependency_overrides.clear()
    firma.llave_privada.cache_clear()


def encabezado(rol: str = "repartidor", usuario_id: int = 7) -> dict[str, str]:
    return {"Authorization": f"Bearer {crear_token(usuario_id, 'rep', rol)}"}


def confirmar(cliente, clave=None, foto=JPEG, usuario_id=7, paquete_id=100, **extra):
    datos = {
        "zona_id": "2",
        "paquete_id": str(paquete_id),
        "resultado": "entregado",
        "clave_idempotencia": str(clave or uuid4()),
        "latitud": "21.8818",
        "longitud": "-102.2916",
    } | extra
    archivos = {"foto": ("evidencia.jpg", foto, "image/jpeg")} if foto is not None else None
    return cliente.post(
        "/entregas", data=datos, files=archivos, headers=encabezado(usuario_id=usuario_id)
    )


def test_entrega_valida_guarda_foto_firma_y_evento(entorno):
    cliente, repositorio, eventos, carpeta = entorno
    respuesta = confirmar(cliente)
    assert respuesta.status_code == 201
    cuerpo = respuesta.json()
    assert cuerpo["repetida"] is False and cuerpo["evento_registrado"] is True
    assert cuerpo["foto_sha256"] == firma.huella(JPEG)
    assert (carpeta / f"{firma.huella(JPEG)}.jpg").read_bytes() == JPEG
    assert eventos.eventos[0]["ubicacion"]["coordinates"] == [-102.2916, 21.8818]
    verificacion = cliente.get("/entregas/1/verificacion", headers=encabezado("supervisor", 2))
    assert verificacion.json() == {"tiene_foto": True, "foto_integra": True, "firma_valida": True}


def test_foto_cambiada_en_el_disco_se_detecta(entorno):
    cliente, repositorio, _, carpeta = entorno
    confirmar(cliente)
    (carpeta / f"{firma.huella(JPEG)}.jpg").write_bytes(JPEG + b"retoque")
    verificacion = cliente.get("/entregas/1/verificacion", headers=encabezado("admin", 1))
    assert verificacion.json()["foto_integra"] is False


def test_firma_alterada_se_detecta(entorno):
    cliente, repositorio, _, _ = entorno
    confirmar(cliente)
    original = repositorio.guardadas[1]
    otra_firma = firma.firmar(Ed25519PrivateKey.generate(), original.foto_sha256)
    repositorio.guardadas[1] = EntregaGuardada(
        **(original.__dict__ | {"firma_ed25519": otra_firma})
    )
    verificacion = cliente.get("/entregas/1/verificacion", headers=encabezado("admin", 1))
    assert verificacion.json()["firma_valida"] is False
    assert (
        firma.verificar(firma.llave_privada().public_key(), original.foto_sha256, "no-es-base64")
        is False
    )


def test_misma_confirmacion_dos_veces_se_guarda_una_vez(entorno):
    cliente, repositorio, eventos, _ = entorno
    clave = uuid4()
    primera = confirmar(cliente, clave)
    segunda = confirmar(cliente, clave)
    assert primera.status_code == 201 and segunda.status_code == 200
    assert segunda.json()["repetida"] is True
    assert primera.json()["entrega_id"] == segunda.json()["entrega_id"]
    assert len(repositorio.guardadas) == 1 and len(eventos.eventos) == 1


def test_repartidor_no_confirma_paquetes_ajenos(entorno):
    cliente, repositorio, _, _ = entorno
    assert confirmar(cliente, usuario_id=8).status_code == 403  # otro repartidor
    assert confirmar(cliente, paquete_id=555).status_code == 403  # paquete de otra ruta
    assert repositorio.guardadas == {}


def test_solo_el_repartidor_confirma(entorno):
    cliente, _, _, _ = entorno
    datos = {
        "zona_id": "2",
        "paquete_id": "100",
        "resultado": "entregado",
        "clave_idempotencia": str(uuid4()),
    }
    respuesta = cliente.post(
        "/entregas",
        data=datos,
        files={"foto": ("f.jpg", JPEG)},
        headers=encabezado("supervisor", 2),
    )
    assert respuesta.status_code == 403


@pytest.mark.parametrize(
    ("cambios", "codigo"),
    [
        ({"foto": None}, 422),  # entregado sin foto
        ({"foto": b"MZ ejecutable"}, 415),  # no es imagen
        ({"foto": b"\xff\xd8\xff" + b"0" * (5 * 1024 * 1024)}, 413),  # más de 5 MB
        ({"resultado": "fallido", "foto": None}, 422),  # fallido sin motivo
        ({"latitud": "95"}, 422),  # coordenada imposible
        ({"clave_idempotencia": "no-es-uuid"}, 422),
    ],
)
def test_validaciones(entorno, cambios, codigo):
    cliente, repositorio, _, _ = entorno
    foto = cambios.pop("foto", JPEG)
    assert confirmar(cliente, foto=foto, **cambios).status_code == codigo
    assert repositorio.guardadas == {}


def test_fallido_con_motivo_y_png(entorno):
    cliente, repositorio, _, _ = entorno
    respuesta = confirmar(cliente, foto=PNG, resultado="fallido", motivo_fallo="Nadie en casa")
    assert respuesta.status_code == 201
    assert repositorio.estado == "fallido"
    # Ya no está en ruta: confirmar otra vez con otra clave es un cambio de estado inválido.
    assert confirmar(cliente).status_code == 409


def test_mi_ruta_e_iniciar(entorno):
    cliente, _, _, _ = entorno
    ruta = cliente.get("/mi-ruta", headers=encabezado())
    assert ruta.status_code == 200 and ruta.json()[0]["direccion"] == "Calle 1 #2"
    assert cliente.get("/mi-ruta", headers=encabezado("supervisor", 2)).status_code == 403
    assert cliente.post("/mi-ruta/iniciar", headers=encabezado()).json() == {"paquetes_en_ruta": 3}


class ConexionFalsa:
    def __init__(self, respuestas):
        self.respuestas = list(respuestas)
        self.consultas = []
        self.rowcount = 4

    def __enter__(self):
        return self

    def __exit__(self, *args):
        return None

    def execute(self, consulta, parametros=None):
        self.consultas.append((consulta, parametros))
        return self

    def fetchone(self):
        return self.respuestas.pop(0)

    def fetchall(self):
        return self.respuestas


def test_repositorio_fija_el_usuario_y_rechaza_ajenos():
    from zonalia.datos.entregas import NuevaEntrega

    conexion = ConexionFalsa([None, None])  # sin entrega previa, sin asignación
    nueva = NuevaEntrega(2, 100, "entregado", None, None, None, uuid4(), None, None, None)
    with pytest.raises(PaqueteAjenoError):
        RepositorioEntregas(lambda: conexion).registrar(nueva, 7, datetime.now().date())
    assert conexion.consultas[0] == ("SELECT set_config('zonalia.usuario_id', %s, true)", ("7",))


def test_repositorio_guarda_y_regresa_repetida():
    from zonalia.datos.entregas import NuevaEntrega

    ahora = datetime.now(UTC)
    nueva = NuevaEntrega(2, 100, "entregado", None, None, None, uuid4(), "a.jpg", "h", "f")
    conexion = ConexionFalsa([None, (55,), (9, ahora)])
    guardada, repetida = RepositorioEntregas(lambda: conexion).registrar(nueva, 7, ahora.date())
    assert (guardada.entrega_id, repetida) == (9, False)
    assert any("UPDATE paquete SET estado" in c for c, _ in conexion.consultas)
    previa = (9, 2, 100, "entregado", ahora, "a.jpg", "h", "f")
    guardada, repetida = RepositorioEntregas(lambda: ConexionFalsa([None, previa][1:])).registrar(
        nueva, 7, ahora.date()
    )
    assert repetida is True
    assert RepositorioEntregas(lambda: ConexionFalsa([3])).iniciar_ruta(7, ahora.date()) == 4


def test_sin_foto_por_la_limpieza_la_firma_se_sigue_comprobando(entorno):
    cliente, repositorio, _, _ = entorno
    confirmar(cliente)
    original = repositorio.guardadas[1]
    repositorio.guardadas[1] = EntregaGuardada(**(original.__dict__ | {"foto_ruta": None}))
    verificacion = cliente.get("/entregas/1/verificacion", headers=encabezado("admin", 1))
    assert verificacion.json() == {"tiene_foto": False, "foto_integra": None, "firma_valida": True}
