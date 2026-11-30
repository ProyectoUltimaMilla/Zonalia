"""Une datos, indicadores y gráficas (#36). La usan la API y la terminal.

Uso:  python -m zonalia.analisis.reportes ../docs/analisis
      (guarda los 4 PNG y resumen.md con los números de cada indicador)
"""

import sys
from collections.abc import Callable
from pathlib import Path
from typing import Any

import pandas as pd
import psycopg
from pymongo import MongoClient
from pymongo.database import Database

from zonalia.analisis import datos_analisis as datos
from zonalia.analisis import graficas
from zonalia.analisis import indicadores as calc
from zonalia.analisis.conexion import conninfo_analisis
from zonalia.datos.eventos import uri_mongo


def _paquetes(base: Database, conexion: Any) -> bytes:
    return graficas.grafica_paquetes_por_dia(calc.paquetes_por_dia_y_zona(datos.paquetes(conexion)))


def _primer_intento(base: Database, conexion: Any) -> bytes:
    tasa = calc.primer_intento_por_zona(datos.entregas(base, conexion))
    return graficas.grafica_primer_intento(tasa)


def _minutos(base: Database, conexion: Any) -> bytes:
    minutos = calc.minutos_por_entrega(datos.entregas(base, conexion))
    return graficas.grafica_minutos_por_entrega(minutos)


def _fallas(base: Database, conexion: Any) -> bytes:
    tabla = calc.fallas_por_colonia(datos.incidencias(base), datos.colonias(conexion))
    return graficas.grafica_fallas_por_colonia(tabla)


# El nombre de cada indicador es el que va en la URL: GET /reportes/{indicador}.
INDICADORES: dict[str, Callable[[Database, Any], bytes]] = {
    "paquetes-por-dia": _paquetes,
    "primer-intento": _primer_intento,
    "minutos-por-entrega": _minutos,
    "fallas-por-colonia": _fallas,
}


def markdown(tabla: pd.DataFrame) -> str:
    """Tabla de pandas a Markdown, sin depender de otra biblioteca."""
    columnas = [str(c) for c in tabla.columns]
    filas = ["| " + " | ".join(columnas) + " |", "|" + " --- |" * len(columnas)]
    filas += [
        "| " + " | ".join(str(v) for v in fila) + " |" for fila in tabla.itertuples(index=False)
    ]
    return "\n".join(filas)


def generar(indicador: str, base: Database, conectar: Callable[[], Any]) -> bytes:
    with conectar() as conexion:
        return INDICADORES[indicador](base, conexion)


def main(carpeta: Path) -> None:
    carpeta.mkdir(parents=True, exist_ok=True)
    base = MongoClient(uri_mongo(), serverSelectionTimeoutMS=3000)["zonalia"]
    conninfo = conninfo_analisis()
    with psycopg.connect(conninfo) as conexion:
        entregas = datos.entregas(base, conexion)
        tabla_paquetes = calc.paquetes_por_dia_y_zona(datos.paquetes(conexion))
        tasa = calc.primer_intento_por_zona(entregas)
        minutos = calc.minutos_por_entrega(entregas)
        fallas = calc.fallas_por_colonia(datos.incidencias(base), datos.colonias(conexion))
    archivos = {
        "1_paquetes_por_dia_y_zona.png": graficas.grafica_paquetes_por_dia(tabla_paquetes),
        "2_primer_intento_por_zona.png": graficas.grafica_primer_intento(tasa),
        "3_minutos_por_entrega.png": graficas.grafica_minutos_por_entrega(minutos),
        "4_fallas_por_colonia.png": graficas.grafica_fallas_por_colonia(fallas),
    }
    for nombre, png in archivos.items():
        (carpeta / nombre).write_bytes(png)
    resumen = [
        "# Números de los indicadores",
        "",
        f"Entregas analizadas: {len(entregas)}",
        "",
        "## Paquetes por día y zona (últimos 14 días)",
        "",
        markdown(tabla_paquetes.reset_index()),
        "",
        "## Primer intento por zona (%)",
        "",
        markdown(tasa.rename("porcentaje").reset_index()),
        "",
        "## Minutos por entrega (promedio por repartidor)",
        "",
        markdown(minutos.rename("minutos").reset_index()),
        "",
        "## Colonias con más fallas",
        "",
        markdown(fallas),
        "",
    ]
    (carpeta / "resumen.md").write_text("\n".join(resumen), encoding="utf-8")
    print(f"Listo: {len(archivos)} gráficas y resumen.md en {carpeta}")


if __name__ == "__main__":
    main(Path(sys.argv[1] if len(sys.argv) > 1 else "salida/analisis"))
