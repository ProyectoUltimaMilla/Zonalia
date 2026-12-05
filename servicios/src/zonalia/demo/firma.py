"""Firma de las órdenes de la demostración de fallas (#140).

La API (N1) y el agente de cada máquina comparten una llave (DEMO_LLAVE, fuera del repo).
Cada orden lleva la hora y un HMAC-SHA256 de "hora + orden": sin la llave no se puede
crear una orden válida, y una orden copiada deja de servir a los 30 segundos.
"""

import hashlib
import hmac
import time

VIGENCIA_SEGUNDOS = 30
LARGO_MINIMO_LLAVE = 32


def firmar(llave: str, orden: str, hora: int | None = None) -> tuple[str, str]:
    """Regresa (hora, firma) para mandar en los encabezados X-Demo-Hora y X-Demo-Firma."""
    marca = str(int(time.time()) if hora is None else hora)
    firma = hmac.new(llave.encode(), f"{marca}\n{orden}".encode(), hashlib.sha256).hexdigest()
    return marca, firma


def es_valida(llave: str, orden: str, hora: str, firma: str, ahora: float | None = None) -> bool:
    """True solo si la firma corresponde a la orden y la hora está dentro de la vigencia."""
    if len(llave) < LARGO_MINIMO_LLAVE or not hora.isdigit():
        return False
    momento = time.time() if ahora is None else ahora
    if abs(momento - int(hora)) > VIGENCIA_SEGUNDOS:
        return False
    _, esperada = firmar(llave, orden, int(hora))
    return hmac.compare_digest(esperada, firma)
