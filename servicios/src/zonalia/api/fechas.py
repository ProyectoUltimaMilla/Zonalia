"""Fecha de hoy en Aguascalientes.

El servidor (Docker) trabaja en UTC: después de las 6 p. m. en Aguascalientes, en UTC ya es
el día siguiente. Las rutas son "del día" del centro de distribución, así que la fecha
siempre se calcula con la zona horaria de México.
"""

from datetime import date, datetime
from zoneinfo import ZoneInfo

ZONA_HORARIA = ZoneInfo("America/Mexico_City")


def hoy() -> date:
    return datetime.now(ZONA_HORARIA).date()
