"""Agente de la demostración de fallas (#140): python -m zonalia.demo

Corre en cada máquina con el perfil "demo" de compose y solo acepta, de la API de N1:
  GET  /estado            -> estado de su contenedor
  POST /accion/{accion}   -> detener, arrancar, pausar o reanudar su contenedor
Cada petición lleva X-Demo-Hora y X-Demo-Firma (firma.py). Todo lo demás es 404.
"""

import json
import logging
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

from zonalia.demo.docker import ACCIONES, Contenedor
from zonalia.demo.firma import LARGO_MINIMO_LLAVE, es_valida

registro = logging.getLogger("zonalia.demo")


def crear_manejador(llave: str, contenedor: Contenedor) -> type[BaseHTTPRequestHandler]:
    class Manejador(BaseHTTPRequestHandler):
        server_version = "zonalia-demo"
        sys_version = ""

        def _responder(self, codigo: int, datos: dict[str, str]) -> None:
            cuerpo = json.dumps(datos).encode()
            self.send_response(codigo)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(cuerpo)))
            self.end_headers()
            self.wfile.write(cuerpo)

        def _autorizada(self, orden: str) -> bool:
            hora = self.headers.get("X-Demo-Hora", "")
            firma = self.headers.get("X-Demo-Firma", "")
            if es_valida(llave, orden, hora, firma):
                return True
            registro.warning("orden rechazada: %s desde %s", orden, self.client_address[0])
            self._responder(401, {"detail": "firma inválida o vencida"})
            return False

        def do_GET(self) -> None:  # noqa: N802 (nombre que pide http.server)
            if self.path != "/estado":
                self._responder(404, {"detail": "no existe"})
                return
            if self._autorizada("estado"):
                self._responder(200, {"estado": contenedor.estado()})

        def do_POST(self) -> None:  # noqa: N802
            accion = self.path.removeprefix("/accion/")
            if not self.path.startswith("/accion/") or accion not in ACCIONES:
                self._responder(404, {"detail": "no existe"})
                return
            if not self._autorizada(accion):
                return
            try:
                estado = contenedor.hacer(accion)
            except RuntimeError as error:
                registro.error("falló %s: %s", accion, error)
                self._responder(502, {"detail": "Docker no pudo hacer la acción"})
                return
            registro.warning("acción %s -> %s (%s)", accion, estado, contenedor.nombre)
            self._responder(200, {"estado": estado})

        def log_message(self, formato: str, *argumentos: object) -> None:
            registro.info("%s %s", self.client_address[0], formato % argumentos)

    return Manejador


def main() -> None:
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s")
    llave = os.environ.get("DEMO_LLAVE", "")
    if len(llave) < LARGO_MINIMO_LLAVE:
        raise SystemExit("DEMO_LLAVE debe existir en el .env y tener al menos 32 caracteres")
    contenedor = Contenedor(os.environ["DEMO_CONTENEDOR"])
    puerto = int(os.environ.get("DEMO_PUERTO", "9443"))
    # Dentro del contenedor escucha en todas sus interfaces; compose solo publica el
    # puerto en la IP de Tailscale de la máquina (DEMO_IP_PUBLICACION).
    servidor = ThreadingHTTPServer(("0.0.0.0", puerto), crear_manejador(llave, contenedor))  # noqa: S104  # nosec B104
    registro.info("agente de demo listo para %s en el puerto %s", contenedor.nombre, puerto)
    servidor.serve_forever()


if __name__ == "__main__":
    main()
