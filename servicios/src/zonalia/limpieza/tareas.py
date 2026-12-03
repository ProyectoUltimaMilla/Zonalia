"""Las tareas de la limpieza (#104), separadas del ciclo para poder probarlas.

1. Destinatarios: 30 días después de que su paquete terminó se anonimizan con la
   función anonimizar_destinatarios() de db/esquema/013_limpieza.sql.
2. Fotos de entrega: 30 días después de la entrega se borra la imagen. La huella SHA-256
   y la firma Ed25519 se quedan en la base.
3. Bitácora de accesos (#16): se quitan las líneas de hace más de 12 meses.
"""

import json
import os
import tempfile
from collections.abc import Callable
from datetime import UTC, datetime, timedelta
from pathlib import Path
from typing import Any

DIAS_DESTINATARIO = 30
DIAS_FOTOS = 30
DIAS_BITACORA = 365  # 12 meses

# Fotos de entregas de hace más de N días que ningún renglón más nuevo usa (el archivo se
# llama como su huella, así que dos entregas con la misma foto comparten archivo).
_FOTOS_VENCIDAS = """
SELECT e.entrega_id, e.foto_ruta
FROM entrega e
WHERE e.foto_ruta IS NOT NULL
  AND e.registrada_en < now() - make_interval(days => %(dias)s)
  AND NOT EXISTS (
      SELECT 1 FROM entrega n
      WHERE n.foto_ruta = e.foto_ruta
        AND n.registrada_en >= now() - make_interval(days => %(dias)s)
  )
"""


def anonimizar_destinatarios(conectar: Callable[[], Any], dias: int = DIAS_DESTINATARIO) -> int:
    """Regresa cuántos destinatarios se anonimizaron."""
    with conectar() as conexion:
        fila = conexion.execute("SELECT anonimizar_destinatarios(%s)", (dias,)).fetchone()
    return int(fila[0])


def borrar_fotos_vencidas(
    conectar: Callable[[], Any], carpeta: Path, dias: int = DIAS_FOTOS
) -> int:
    """Borra la foto de cada entrega de hace más de `dias` días. Regresa cuántas borró.

    La foto puede mostrar al destinatario o su casa (dato personal). La huella y la firma se
    quedan: siguen probando qué foto se registró, cuándo y que nadie cambió el registro.
    Primero se borra el archivo y luego se vacía foto_ruta; si algo falla a la mitad, la
    siguiente vuelta lo termina (un archivo que ya no existe no es error).
    """
    if dias < 1:
        raise ValueError("Los días deben ser 1 o más")
    borradas = 0
    with conectar() as conexion:
        vencidas = conexion.execute(_FOTOS_VENCIDAS, {"dias": dias}).fetchall()
        for entrega_id, foto_ruta in vencidas:
            # Solo el nombre: aunque la base trajera "../algo", nunca sale de la carpeta.
            (carpeta / Path(foto_ruta).name).unlink(missing_ok=True)
            conexion.execute(
                "UPDATE entrega SET foto_ruta = NULL WHERE entrega_id = %s", (entrega_id,)
            )
            borradas += 1
    return borradas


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
