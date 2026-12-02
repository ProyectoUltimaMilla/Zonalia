"""Las dos tareas de la limpieza (#104), separadas del ciclo para poder probarlas.

1. Destinatarios: 30 días después de que su paquete terminó se anonimizan con la
   función anonimizar_destinatarios() de db/esquema/013_limpieza.sql.
2. Bitácora de accesos (#16): se quitan las líneas de hace más de 12 meses.
"""

import json
import os
import tempfile
from collections.abc import Callable
from datetime import UTC, datetime, timedelta
from pathlib import Path
from typing import Any

DIAS_DESTINATARIO = 30
DIAS_BITACORA = 365  # 12 meses


def anonimizar_destinatarios(conectar: Callable[[], Any], dias: int = DIAS_DESTINATARIO) -> int:
    """Regresa cuántos destinatarios se anonimizaron."""
    with conectar() as conexion:
        fila = conexion.execute("SELECT anonimizar_destinatarios(%s)", (dias,)).fetchone()
    return int(fila[0])


def recortar_bitacora(
    ruta: Path, dias: int = DIAS_BITACORA, ahora: datetime | None = None
) -> tuple[int, int]:
    """Deja en el archivo solo las líneas de los últimos `dias` días.

    Regresa (quitadas, conservadas). Una línea que no se puede leer se conserva:
    la limpieza nunca borra lo que no entiende. El archivo se reescribe en uno
    temporal y luego se reemplaza, así nunca queda a medias.
    """
    if not ruta.exists():
        return 0, 0
    limite = (ahora or datetime.now(UTC)) - timedelta(days=dias)
    quitadas = conservadas = 0
    descriptor, temporal = tempfile.mkstemp(dir=ruta.parent, prefix=".recorte-")
    with (
        ruta.open(encoding="utf-8") as entrada,
        os.fdopen(descriptor, "w", encoding="utf-8") as salida,
    ):
        for linea in entrada:
            if _es_vieja(linea, limite):
                quitadas += 1
            else:
                salida.write(linea)
                conservadas += 1
    os.replace(temporal, ruta)
    return quitadas, conservadas


def _es_vieja(linea: str, limite: datetime) -> bool:
    try:
        hora = datetime.fromisoformat(json.loads(linea)["hora"])
    except (ValueError, KeyError, TypeError):
        return False
    if hora.tzinfo is None:
        hora = hora.replace(tzinfo=UTC)
    return hora < limite
