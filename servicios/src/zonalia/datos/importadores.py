"""Importadores de manifiestos y limpieza con pandas (#22).

Un manifiesto es la lista de paquetes que llega de la paquetería cada día, en CSV o JSON.
Antes de guardarlo se limpia: se quitan espacios, se valida el código postal contra el
catálogo de SEPOMEX (#9), se encuentra la colonia y su zona con el Clasificador (#20) y se
quitan las guías repetidas. Lo que no pasa queda en un reporte de rechazados en CSV.
"""

import csv
import json
from abc import ABC, abstractmethod
from dataclasses import dataclass
from pathlib import Path

import pandas as pd

from zonalia.dominio.clasificador import Clasificador
from zonalia.dominio.errores import ZonaliaError
from zonalia.dominio.modelos import Colonia

COLUMNAS = [
    "guia",
    "fecha_recepcion",
    "destinatario",
    "telefono",
    "calle_numero",
    "referencias",
    "colonia",
    "codigo_postal",
    "peso_kg",
]
OBLIGATORIAS = ["guia", "fecha_recepcion", "destinatario", "calle_numero", "colonia"]


class ManifiestoInvalidoError(ZonaliaError):
    """El archivo no se puede leer o le faltan columnas."""


@dataclass
class ResultadoImportacion:
    aceptados: pd.DataFrame
    rechazados: pd.DataFrame
    duplicados: int

    @property
    def resumen(self) -> dict[str, int]:
        return {
            "aceptados": len(self.aceptados),
            "rechazados": len(self.rechazados),
            "duplicados": self.duplicados,
        }

    def escribir_rechazados(self, ruta: Path) -> None:
        """Guarda los rechazados con su motivo, para corregirlos y volver a importar.

        Las celdas que empiezan con = + - @ se guardan con un apóstrofo delante (#37): si no,
        Excel las ejecuta como fórmula al abrir el archivo (inyección de fórmulas en CSV).
        """
        ruta.parent.mkdir(parents=True, exist_ok=True)
        with open(ruta, "w", newline="", encoding="utf-8") as archivo:
            self.rechazados.map(neutralizar_formula).to_csv(archivo, index=False)


def neutralizar_formula(valor: object) -> object:
    """'=SUMA(A1)' -> "'=SUMA(A1)". Excel muestra el texto en lugar de ejecutarlo."""
    if isinstance(valor, str) and valor[:1] in ("=", "+", "-", "@", "\t", "\r"):
        return "'" + valor
    return valor


def cargar_catalogo(ruta: Path) -> list[Colonia]:
    """Lee db/catalogos/colonias_ags.csv (#9)."""
    with open(ruta, newline="", encoding="utf-8") as archivo:
        return [
            Colonia(
                int(fila["id_sepomex"]),
                fila["codigo_postal"],
                fila["colonia"],
                fila["tipo_asentamiento"],
                int(fila["zona_id"]),
            )
            for fila in csv.DictReader(archivo)
        ]


class ImportadorManifiesto(ABC):
    """Interfaz común. Cada formato solo dice cómo leer; la limpieza es la misma."""

    def __init__(self, clasificador: Clasificador) -> None:
        self.clasificador = clasificador

    @abstractmethod
    def leer(self, ruta: Path) -> pd.DataFrame:
        """Devuelve el manifiesto tal como viene, todo como texto."""

    def importar(self, ruta: Path) -> ResultadoImportacion:
        datos = self.leer(ruta)
        faltan = set(COLUMNAS) - set(datos.columns)
        if faltan:
            raise ManifiestoInvalidoError(f"Faltan columnas: {', '.join(sorted(faltan))}")
        return self.limpiar(datos[COLUMNAS])

    def limpiar(self, datos: pd.DataFrame) -> ResultadoImportacion:
        datos = datos.fillna("").astype(str).apply(lambda columna: columna.str.strip())
        datos["motivo"] = ""

        # 1. Campos obligatorios vacíos.
        for columna in OBLIGATORIAS:
            vacio = (datos[columna] == "") & (datos["motivo"] == "")
            datos.loc[vacio, "motivo"] = f"Falta {columna}"

        # 2. Peso: si viene, debe ser un número mayor que cero.
        peso = pd.to_numeric(datos["peso_kg"], errors="coerce")
        peso_malo = (datos["peso_kg"] != "") & ~(peso > 0) & (datos["motivo"] == "")
        datos.loc[peso_malo, "motivo"] = "Peso inválido"

        # 2b. Fecha de recepción con formato AAAA-MM-DD (#30: se guarda en la base como date).
        fecha = pd.to_datetime(datos["fecha_recepcion"], format="%Y-%m-%d", errors="coerce")
        fecha_mala = fecha.isna() & (datos["motivo"] == "")
        datos.loc[fecha_mala, "motivo"] = "Fecha inválida (debe ser AAAA-MM-DD)"

        # 3. Código postal y colonia contra el catálogo: de ahí salen la colonia y la zona.
        datos["colonia_id"] = pd.NA
        datos["zona_id"] = pd.NA
        for indice, fila in datos[datos["motivo"] == ""].iterrows():
            try:
                colonia = self.clasificador.colonia(fila["codigo_postal"], fila["colonia"])
            except ZonaliaError as error:
                datos.loc[indice, "motivo"] = str(error)
            else:
                datos.loc[indice, ["colonia", "colonia_id", "zona_id"]] = [
                    colonia.nombre,
                    colonia.colonia_id,
                    colonia.zona_id,
                ]

        # 4. Guías repetidas: se queda la primera, las demás se rechazan.
        repetida = datos.duplicated(subset="guia", keep="first") & (datos["guia"] != "")
        duplicados = int((repetida & (datos["motivo"] == "")).sum())
        datos.loc[repetida & (datos["motivo"] == ""), "motivo"] = "Guía duplicada"

        aceptados = datos[datos["motivo"] == ""].drop(columns="motivo")
        aceptados = aceptados.astype({"colonia_id": "int64", "zona_id": "int64"})
        rechazados = datos[datos["motivo"] != ""][[*COLUMNAS, "motivo"]]
        return ResultadoImportacion(
            aceptados.reset_index(drop=True), rechazados.reset_index(drop=True), duplicados
        )


class ImportadorCSV(ImportadorManifiesto):
    def leer(self, ruta: Path) -> pd.DataFrame:
        try:
            with open(ruta, newline="", encoding="utf-8") as archivo:
                return pd.read_csv(archivo, dtype=str, keep_default_na=False)
        except (OSError, UnicodeDecodeError, pd.errors.ParserError) as error:
            raise ManifiestoInvalidoError(f"No se pudo leer {ruta.name}: {error}") from error


class ImportadorJSON(ImportadorManifiesto):
    def leer(self, ruta: Path) -> pd.DataFrame:
        try:
            with open(ruta, encoding="utf-8") as archivo:
                filas = json.load(archivo)
        except (OSError, UnicodeDecodeError, json.JSONDecodeError) as error:
            raise ManifiestoInvalidoError(f"No se pudo leer {ruta.name}: {error}") from error
        if not isinstance(filas, list):
            raise ManifiestoInvalidoError("El JSON debe ser una lista de paquetes")
        # Cada valor debe ser texto o número (#37). Un objeto como {"$gt": ""} o una lista
        # pasaría como texto raro a la base y, en MongoDB, sería un operador de consulta.
        for numero, fila in enumerate(filas, start=1):
            if not isinstance(fila, dict):
                raise ManifiestoInvalidoError(f"La fila {numero} no es un objeto")
            for columna, valor in fila.items():
                if not isinstance(valor, str | int | float | type(None)):
                    raise ManifiestoInvalidoError(
                        f"La fila {numero} tiene en {columna} algo que no es texto ni número"
                    )
        return pd.DataFrame(filas, dtype=str)


def importador_para(ruta: Path, clasificador: Clasificador) -> ImportadorManifiesto:
    """Elige el importador según la extensión del archivo."""
    importadores: dict[str, type[ImportadorManifiesto]] = {
        ".csv": ImportadorCSV,
        ".json": ImportadorJSON,
    }
    clase = importadores.get(ruta.suffix.lower())
    if clase is None:
        raise ManifiestoInvalidoError(f"Formato no soportado: {ruta.suffix}")
    return clase(clasificador)
