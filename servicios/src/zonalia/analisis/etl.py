"""ETL de PostgreSQL a la base analítica de MongoDB (#29).

Uso:  python -m zonalia.analisis.etl

Lee con la cuenta de análisis (solo lectura) y llena cuatro colecciones de la base `zonalia`:

| Colección    | Un documento por...                          | Sale de                          |
| eventos      | cambio de estado y cada entrega              | paquete_historial y entrega      |
| ubicaciones  | entrega con coordenadas (GeoJSON)            | entrega                          |
| incidencias  | entrega fallida, con su motivo y colonia     | entrega, asignacion y paquete    |
| analisis     | día y zona: totales y tasa de fallo          | entrega agrupada por día y zona  |

Se puede correr las veces que sea: borra lo que cargó la vez anterior y lo vuelve a cargar.
Los eventos que guarda la API en vivo (#27) no tienen origen "etl" y no se tocan.
"""

import logging
from collections.abc import Callable, Iterable, Iterator
from datetime import UTC, datetime
from typing import Any

import psycopg
from pymongo import ASCENDING, MongoClient
from pymongo.database import Database

from zonalia.analisis.conexion import conninfo_analisis
from zonalia.datos.eventos import uri_mongo

bitacora = logging.getLogger("zonalia.etl")

LOTE = 5000
ORIGEN = "etl"

SQL_HISTORIAL = """
SELECT zona_id, paquete_id, estado_anterior, estado_nuevo, cambiado_por, cambiado_en
FROM paquete_historial ORDER BY historial_id
"""

# Entregas con su paquete, colonia y repartidor (por la ruta de la asignación).
SQL_ENTREGAS = """
SELECT e.entrega_id, a.zona_id, a.paquete_id, p.colonia_id, r.repartidor_id, e.resultado,
       e.motivo_fallo, e.latitud, e.longitud, e.registrada_en
FROM entrega e
JOIN asignacion a ON a.asignacion_id = e.asignacion_id
JOIN ruta r ON r.ruta_id = a.ruta_id
JOIN paquete p ON p.zona_id = a.zona_id AND p.paquete_id = a.paquete_id
ORDER BY e.entrega_id
"""

# Indicadores por día y zona. El día se toma en la hora de Aguascalientes.
SQL_ANALISIS = """
SELECT (e.registrada_en AT TIME ZONE 'America/Mexico_City')::date AS fecha, a.zona_id,
       count(*) AS total,
       count(*) FILTER (WHERE e.resultado = 'entregado') AS entregados,
       count(*) FILTER (WHERE e.resultado = 'fallido') AS fallidos
FROM entrega e JOIN asignacion a ON a.asignacion_id = e.asignacion_id
GROUP BY 1, 2 ORDER BY 1, 2
"""


def con_zona(fecha: datetime) -> datetime:
    return fecha if fecha.tzinfo else fecha.replace(tzinfo=UTC)


def evento_de_historial(fila: tuple) -> dict[str, Any]:
    zona, paquete, anterior, nuevo, por, en = fila
    return {
        "tipo": "cambio_estado",
        "zona_id": zona,
        "paquete_id": paquete,
        "estado_anterior": anterior,
        "estado_nuevo": nuevo,
        "cambiado_por": por,
        "registrado_en": con_zona(en),
        "origen": ORIGEN,
    }


def punto(latitud: Any, longitud: Any) -> dict[str, Any] | None:
    """GeoJSON pide [longitud, latitud], en ese orden."""
    if latitud is None or longitud is None:
        return None
    return {"type": "Point", "coordinates": [float(longitud), float(latitud)]}


def documentos_de_entrega(fila: tuple) -> dict[str, dict[str, Any]]:
    """Una entrega da un evento y, según el caso, una ubicación o una incidencia."""
    entrega, zona, paquete, colonia, repartidor, resultado, motivo, lat, lon, en = fila
    en = con_zona(en)
    ubicacion = punto(lat, lon)
    documentos = {
        "eventos": {
            "tipo": "entrega",
            "entrega_id": entrega,
            "zona_id": zona,
            "paquete_id": paquete,
            "resultado": resultado,
            "motivo": motivo,
            "repartidor_id": repartidor,
            "ubicacion": ubicacion,
            "registrado_en": en,
            "origen": ORIGEN,
        }
    }
    if ubicacion is not None:
        documentos["ubicaciones"] = {
            "entrega_id": entrega,
            "zona_id": zona,
            "paquete_id": paquete,
            "repartidor_id": repartidor,
            "punto": ubicacion,
            "registrado_en": en,
        }
    if resultado == "fallido":
        documentos["incidencias"] = {
            "entrega_id": entrega,
            "zona_id": zona,
            "paquete_id": paquete,
            "colonia_id": colonia,
            "repartidor_id": repartidor,
            "motivo": motivo,
            "fecha": datetime(en.year, en.month, en.day, tzinfo=UTC),
        }
    return documentos


def indicador(fila: tuple) -> dict[str, Any]:
    fecha, zona, total, entregados, fallidos = fila
    return {
        "fecha": datetime(fecha.year, fecha.month, fecha.day, tzinfo=UTC),
        "zona_id": zona,
        "total": total,
        "entregados": entregados,
        "fallidos": fallidos,
        "tasa_fallo": round(fallidos / total, 4) if total else 0.0,
    }


def en_lotes(documentos: Iterable[dict], tamano: int = LOTE) -> Iterator[list[dict]]:
    lote: list[dict] = []
    for documento in documentos:
        lote.append(documento)
        if len(lote) == tamano:
            yield lote
            lote = []
    if lote:
        yield lote


def preparar(base: Database) -> None:
    """Índices de las consultas frecuentes (se crean una vez; si ya existen, no pasa nada)."""
    base.eventos.create_index(
        [("zona_id", ASCENDING), ("paquete_id", ASCENDING), ("registrado_en", ASCENDING)],
        name="eventos_por_paquete",
    )
    base.eventos.create_index([("tipo", ASCENDING), ("registrado_en", ASCENDING)])
    # Una entrega da un solo evento, la haya anotado la API en vivo (#27) o el ETL.
    base.eventos.create_index(
        "entrega_id",
        unique=True,
        partialFilterExpression={"tipo": "entrega"},
        name="una_vez_por_entrega",
    )
    base.ubicaciones.create_index([("punto", "2dsphere")])
    base.ubicaciones.create_index([("repartidor_id", ASCENDING), ("registrado_en", ASCENDING)])
    base.incidencias.create_index([("zona_id", ASCENDING), ("fecha", ASCENDING)])
    base.incidencias.create_index([("motivo", ASCENDING)])
    base.analisis.create_index([("fecha", ASCENDING), ("zona_id", ASCENDING)], unique=True)


def leer(conexion: Any, consulta: str) -> Iterator[tuple]:
    """Cursor del lado del servidor: trae las filas de 10 000 en 10 000, no todas a memoria."""
    with conexion.cursor(name="etl") as cursor:
        cursor.itersize = 10_000
        cursor.execute(consulta)
        yield from cursor


def cargar(base: Database, conectar: Callable[[], Any]) -> dict[str, int]:
    # Primero se borra lo de la vez anterior; luego los índices (el único no deja duplicados).
    base.eventos.delete_many({"origen": ORIGEN})
    for coleccion in ("ubicaciones", "incidencias", "analisis"):
        base[coleccion].delete_many({})
    preparar(base)

    cuentas = dict.fromkeys(("eventos", "ubicaciones", "incidencias", "analisis"), 0)

    def guardar(coleccion: str, lote: list[dict]) -> None:
        base[coleccion].insert_many(lote, ordered=False)
        cuentas[coleccion] += len(lote)

    with conectar() as conexion:
        for lote in en_lotes(map(evento_de_historial, leer(conexion, SQL_HISTORIAL))):
            guardar("eventos", lote)
        bitacora.info("historial: %s eventos", cuentas["eventos"])

        # Las entregas que la API ya anotó en vivo no se vuelven a meter como evento.
        en_vivo = set(
            base.eventos.distinct("entrega_id", {"tipo": "entrega", "origen": {"$ne": ORIGEN}})
        )
        pendientes: dict[str, list[dict]] = {"eventos": [], "ubicaciones": [], "incidencias": []}
        for fila in leer(conexion, SQL_ENTREGAS):
            for coleccion, documento in documentos_de_entrega(fila).items():
                if coleccion == "eventos" and documento["entrega_id"] in en_vivo:
                    continue
                pendientes[coleccion].append(documento)
                if len(pendientes[coleccion]) == LOTE:
                    guardar(coleccion, pendientes[coleccion])
                    pendientes[coleccion] = []
        for coleccion, lote in pendientes.items():
            if lote:
                guardar(coleccion, lote)

        for lote in en_lotes(map(indicador, leer(conexion, SQL_ANALISIS))):
            guardar("analisis", lote)
    return cuentas


def main() -> None:
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s")
    inicio = datetime.now(UTC)
    base = MongoClient(uri_mongo(), serverSelectionTimeoutMS=3000)["zonalia"]
    conninfo = conninfo_analisis()
    cuentas = cargar(base, lambda: psycopg.connect(conninfo))
    segundos = (datetime.now(UTC) - inicio).total_seconds()
    for coleccion, cuantos in cuentas.items():
        print(f"  {coleccion}: {cuantos} documentos")
    print(f"ETL terminado en {segundos:.0f} s.")


if __name__ == "__main__":
    main()
