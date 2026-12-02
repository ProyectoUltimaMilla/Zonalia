"""Cálculo de los 4 indicadores del análisis (#36) con pandas.

Cada función recibe DataFrames ya leídos y regresa una tabla lista para graficar, así se
prueban sin base de datos. Quién lee los datos está en datos_analisis.py.
"""

import pandas as pd

ZONA_HORARIA = "America/Mexico_City"


def paquetes_por_dia_y_zona(paquetes: pd.DataFrame, dias: int = 14) -> pd.DataFrame:
    """Paquetes recibidos por día (filas) y zona (columnas) en los últimos `dias` días.

    paquetes: columnas fecha (date), zona (nombre) y paquetes (cuántos).
    Los últimos días con menos de la mitad de un día normal (la mediana) se quitan: son
    días que apenas empiezan o cortes de la carga, y en la gráfica parecerían una caída.
    """
    tabla = paquetes.pivot_table(
        index="fecha", columns="zona", values="paquetes", aggfunc="sum", fill_value=0
    ).sort_index()
    totales = tabla.sum(axis=1)
    normal = totales.median()
    while len(tabla) > 1 and totales.iloc[-1] < normal / 2:
        tabla, totales = tabla.iloc[:-1], totales.iloc[:-1]
    return tabla.tail(dias)


def primer_intento_por_zona(entregas: pd.DataFrame) -> pd.Series:
    """Porcentaje de paquetes entregados en su primer intento, por zona.

    entregas: columnas zona, paquete_id, resultado y registrado_en. Si un paquete tuvo
    varios intentos, solo cuenta el primero (el de fecha más antigua).
    """
    primeros = entregas.sort_values("registrado_en").drop_duplicates(
        subset=["zona", "paquete_id"], keep="first"
    )
    tasa = primeros.assign(ok=primeros["resultado"] == "entregado").groupby("zona")["ok"].mean()
    return (tasa * 100).round(1).sort_values()


def minutos_por_entrega(entregas: pd.DataFrame, maximo: float = 120) -> pd.Series:
    """Promedio de minutos entre una entrega y la siguiente de cada repartidor, el mismo día.

    entregas: columnas repartidor, registrado_en. Los huecos de más de `maximo` minutos
    (comida, regreso al centro) no son tiempo de entrega y se dejan fuera, para que no
    inflen el promedio.
    """
    if entregas.empty:
        return pd.Series(
            dtype="float64",
            name="minutos",
            index=pd.Index([], name="repartidor"),
        )
    datos = entregas.sort_values(["repartidor", "registrado_en"]).copy()
    hora_local = datos["registrado_en"].dt.tz_convert(ZONA_HORARIA)
    datos["dia"] = hora_local.dt.date
    datos["minutos"] = (
        datos.groupby(["repartidor", "dia"])["registrado_en"].diff().dt.total_seconds() / 60
    )
    validos = datos[(datos["minutos"] > 0) & (datos["minutos"] <= maximo)]
    return validos.groupby("repartidor")["minutos"].mean().round(1).sort_values()


def fallas_por_colonia(
    incidencias: pd.DataFrame, colonias: pd.DataFrame, cuantas: int = 15
) -> pd.DataFrame:
    """Las `cuantas` colonias con más entregas fallidas, con su zona y el motivo más común.

    incidencias: columnas colonia_id y motivo. colonias: colonia_id, colonia y zona.
    """
    por_colonia = incidencias.groupby("colonia_id").agg(
        fallas=("motivo", "size"), motivo_principal=("motivo", lambda m: m.mode().iat[0])
    )
    tabla = por_colonia.join(colonias.set_index("colonia_id"), how="left")
    return tabla.sort_values("fallas", ascending=False).head(cuantas).reset_index()
