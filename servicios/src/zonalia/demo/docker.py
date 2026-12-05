"""Lo único que el agente sabe hacerle a Docker: 4 acciones sobre UN contenedor (#140).

Habla con el Docker Engine por su socket (/var/run/docker.sock) con la API HTTP de Docker.
No ejecuta comandos de texto: cada acción es una ruta fija de la API, así que no hay forma
de inyectar nada desde la orden.
"""

import http.client
import json
import socket

# Acción de Zonalia -> ruta de la API de Docker (POST /containers/{id}/...).
ACCIONES = {
    "detener": "stop",
    "arrancar": "start",
    "pausar": "pause",
    "reanudar": "unpause",
}


class ConexionSocket(http.client.HTTPConnection):
    """HTTP sobre el socket de Unix de Docker en vez de TCP."""

    def __init__(self, ruta: str, tiempo: float = 20.0) -> None:
        super().__init__("localhost", timeout=tiempo)
        self.ruta = ruta

    def connect(self) -> None:
        self.sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.sock.settimeout(self.timeout)
        self.sock.connect(self.ruta)


class Contenedor:
    """El contenedor que este agente puede tocar (DEMO_CONTENEDOR), y nada más."""

    def __init__(self, nombre: str, socket_docker: str = "/var/run/docker.sock") -> None:
        self.nombre = nombre
        self.socket_docker = socket_docker

    def _pedir(self, metodo: str, ruta: str) -> tuple[int, bytes]:
        conexion = ConexionSocket(self.socket_docker)
        try:
            conexion.request(metodo, ruta)
            respuesta = conexion.getresponse()
            return respuesta.status, respuesta.read()
        finally:
            conexion.close()

    def estado(self) -> str:
        """running, paused, exited... o no_existe."""
        codigo, cuerpo = self._pedir("GET", f"/containers/{self.nombre}/json")
        if codigo != 200:
            return "no_existe"
        return str(json.loads(cuerpo)["State"]["Status"])

    def hacer(self, accion: str) -> str:
        """Aplica la acción y regresa el estado nuevo. Lanza KeyError si no está en ACCIONES."""
        ruta = ACCIONES[accion]
        # 204 = hecho; 304 = ya estaba así (por ejemplo, detener uno ya detenido).
        codigo, cuerpo = self._pedir("POST", f"/containers/{self.nombre}/{ruta}")
        if codigo not in (204, 304):
            raise RuntimeError(f"Docker respondió {codigo}: {cuerpo[:200]!r}")
        return self.estado()
