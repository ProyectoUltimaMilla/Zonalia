"""Limpieza de datos personales (#104): corre en N1 una vez al día.

Uso:  python -m zonalia.limpieza            limpia cada LIMPIEZA_HORAS (24)
      python -m zonalia.limpieza --una-vez  una sola vez (para probar)

Plazos (docs/seguridad/marco-legal.md): datos del destinatario hasta 30 días después de
la entrega (LIMPIEZA_DIAS_DESTINATARIO), foto de la entrega 30 días (LIMPIEZA_DIAS_FOTOS,
en la carpeta EVIDENCIAS_RUTA) y bitácora de accesos 12 meses (LIMPIEZA_DIAS_BITACORA,
solo si BITACORA_ACCESOS_RUTA apunta a un archivo).
"""

import argparse
import logging
import os
import sys
import time
from pathlib import Path

import psycopg

from zonalia.datos.usuarios import conninfo_desde_entorno
from zonalia.limpieza.tareas import (
    DIAS_BITACORA,
    DIAS_DESTINATARIO,
    DIAS_FOTOS,
    anonimizar_destinatarios,
    borrar_fotos_vencidas,
    recortar_bitacora,
)

bitacora = logging.getLogger("zonalia.limpieza")


def limpiar() -> None:
    dias = int(os.environ.get("LIMPIEZA_DIAS_DESTINATARIO", DIAS_DESTINATARIO))
    conninfo = conninfo_desde_entorno()
    try:
        cuantos = anonimizar_destinatarios(lambda: psycopg.connect(conninfo), dias)
        bitacora.info("Destinatarios anonimizados (más de %s días): %s", dias, cuantos)
    except psycopg.Error as error:
        # Si la base no responde hoy, se intenta en la siguiente vuelta; no se pierde nada.
        bitacora.error("No se pudo anonimizar: %s", error)

    dias_fotos = int(os.environ.get("LIMPIEZA_DIAS_FOTOS", DIAS_FOTOS))
    carpeta = Path(os.environ.get("EVIDENCIAS_RUTA", "evidencias"))
    try:
        borradas = borrar_fotos_vencidas(lambda: psycopg.connect(conninfo), carpeta, dias_fotos)
        bitacora.info("Fotos de entrega borradas (más de %s días): %s", dias_fotos, borradas)
    except (psycopg.Error, OSError) as error:
        bitacora.error("No se pudieron borrar las fotos: %s", error)

    ruta = os.environ.get("BITACORA_ACCESOS_RUTA", "")
    if not ruta:
        bitacora.info("Bitácora de accesos en la salida de Docker: no hay archivo que recortar")
        return
    dias_bitacora = int(os.environ.get("LIMPIEZA_DIAS_BITACORA", DIAS_BITACORA))
    quitadas, conservadas = recortar_bitacora(Path(ruta), dias_bitacora)
    bitacora.info("Bitácora de accesos: %s líneas quitadas, %s conservadas", quitadas, conservadas)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--una-vez", action="store_true")
    argumentos = parser.parse_args()
    # A la salida normal (no a la de errores), para que se vea igual en Docker y en PowerShell.
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s", stream=sys.stdout)

    horas = float(os.environ.get("LIMPIEZA_HORAS", "24"))
    while True:
        limpiar()
        if argumentos.una_vez:
            return
        time.sleep(horas * 3600)


if __name__ == "__main__":
    main()
