"""Límite por usuario e IP de fallos de inicio de sesión dentro de un proceso (#95)."""

import math
import os
import time
from _thread import LockType
from collections import deque
from collections.abc import Callable, Iterator
from contextlib import contextmanager
from dataclasses import dataclass, field
from threading import Lock


@dataclass
class IntentoLogin:
    reintentar_en: int
    _resultado: bool | None = field(default=None, init=False)

    def fallo(self) -> None:
        self._resultado = False

    def exito(self) -> None:
        self._resultado = True


@dataclass
class _Contador:
    fallos: deque[float] = field(default_factory=deque)
    pendientes: int = 0


@dataclass
class LimiteIntentos:
    maximo_por_usuario: int = 5
    maximo_por_ip: int = 20
    ventana_segundos: float = 15 * 60
    reloj: Callable[[], float] = time.monotonic
    _contadores: dict[str, _Contador] = field(default_factory=dict, init=False)
    _bloqueo: LockType = field(default_factory=Lock, init=False, repr=False)
    _proxima_limpieza: float = field(default=-math.inf, init=False)

    def __post_init__(self) -> None:
        if min(self.maximo_por_usuario, self.maximo_por_ip, self.ventana_segundos) <= 0:
            raise ValueError("Los límites y la ventana de login deben ser positivos")

    @contextmanager
    def reservar(self, usuario: str, ip: str) -> Iterator[IntentoLogin]:
        """Reserva capacidad en ambas claves hasta registrar el resultado o salir."""
        clave_usuario, clave_ip = f"u:{usuario.lower()}", f"ip:{ip}"
        with self._bloqueo:
            ahora = self.reloj()
            if ahora >= self._proxima_limpieza:
                for clave in tuple(self._contadores):
                    self._depurar(clave, ahora)
                self._proxima_limpieza = ahora + min(60, self.ventana_segundos)
            intento = IntentoLogin(
                max(
                    self._espera(clave_usuario, self.maximo_por_usuario, ahora),
                    self._espera(clave_ip, self.maximo_por_ip, ahora),
                )
            )
            admitido = intento.reintentar_en == 0
            if admitido:
                for clave in (clave_usuario, clave_ip):
                    if clave not in self._contadores:
                        self._contadores[clave] = _Contador()
                    self._contadores[clave].pendientes += 1

        try:
            yield intento
        finally:
            if admitido:
                with self._bloqueo:
                    self._resolver(clave_usuario, clave_ip, intento._resultado)

    def _depurar(self, clave: str, ahora: float) -> _Contador | None:
        contador = self._contadores.get(clave)
        if contador is None:
            return None
        limite = ahora - self.ventana_segundos
        while contador.fallos and contador.fallos[0] <= limite:
            contador.fallos.popleft()
        if contador.fallos or contador.pendientes:
            return contador
        del self._contadores[clave]
        return None

    def _espera(self, clave: str, maximo: int, ahora: float) -> int:
        contador = self._depurar(clave, ahora)
        if contador is None or len(contador.fallos) + contador.pendientes < maximo:
            return 0
        if len(contador.fallos) < maximo:
            # La capacidad depende de intentos en curso, cuyo resultado aún no se conoce.
            return 1
        return max(1, math.ceil(contador.fallos[0] + self.ventana_segundos - ahora))

    def _resolver(self, clave_usuario: str, clave_ip: str, resultado: bool | None) -> None:
        ahora = self.reloj()
        if resultado is True:
            # Los fallos que se confirmen después de este éxito se contabilizan.
            self._contadores[clave_usuario].fallos.clear()
        for clave in (clave_usuario, clave_ip):
            contador = self._contadores[clave]
            contador.pendientes -= 1
            if resultado is False:
                contador.fallos.append(ahora)
            self._depurar(clave, ahora)


def desde_entorno() -> LimiteIntentos:
    return LimiteIntentos(
        maximo_por_usuario=int(os.environ.get("LOGIN_MAX_INTENTOS", "5")),
        maximo_por_ip=int(os.environ.get("LOGIN_MAX_INTENTOS_IP", "20")),
        ventana_segundos=60 * int(os.environ.get("LOGIN_MINUTOS_BLOQUEO", "15")),
    )


# Uno para toda la API. Las pruebas lo reemplazan con dependency_overrides.
_limite = desde_entorno()


def obtener_limite() -> LimiteIntentos:
    return _limite
