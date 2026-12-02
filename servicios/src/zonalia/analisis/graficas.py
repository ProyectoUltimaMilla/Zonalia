"""Las 4 gráficas del análisis (#36) con Matplotlib. Cada función regresa el PNG en bytes.

Uso desde la terminal (guarda los 4 PNG y un resumen en la carpeta que digas):
    python -m zonalia.analisis.graficas ../docs/analisis
"""

import io

import matplotlib

matplotlib.use("Agg")  # sin ventana: sirve en un servidor y en la CI

import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402
import pandas as pd  # noqa: E402
from matplotlib.patches import Patch  # noqa: E402

COLORES = {
    "Centro": "#2a6fdb",
    "Norte": "#e07b39",
    "Oriente": "#3a9e6a",
    "Sur": "#9b59b6",
    "Poniente": "#c9a227",
}
NOTA = "Datos sintéticos de Zonalia (semilla 2026)"
DIAS = ["Lun", "Mar", "Mié", "Jue", "Vie", "Sáb", "Dom"]

plt.rcParams.update({"font.size": 10, "axes.spines.top": False, "axes.spines.right": False})


def _png(figura: plt.Figure) -> bytes:
    figura.text(0.99, 0.01, NOTA, ha="right", fontsize=8, color="gray")
    figura.tight_layout()
    salida = io.BytesIO()
    figura.savefig(salida, format="png", dpi=150)
    plt.close(figura)
    return salida.getvalue()


def grafica_paquetes_por_dia(tabla: pd.DataFrame) -> bytes:
    """Barras apiladas: cada barra es un día y suma los paquetes de las 5 zonas."""
    figura, eje = plt.subplots(figsize=(9, 4.2))
    base = np.zeros(len(tabla))
    etiquetas = [f"{DIAS[d.weekday()]} {d.day}" for d in tabla.index]
    for zona in [z for z in COLORES if z in tabla.columns]:
        eje.bar(etiquetas, tabla[zona], bottom=base, label=zona, color=COLORES[zona], width=0.7)
        base += tabla[zona].to_numpy()
    eje.set_title("Paquetes recibidos por día y zona", loc="left", fontweight="bold")
    eje.set_ylabel("Paquetes")
    eje.legend(ncol=5, frameon=False, loc="upper left", bbox_to_anchor=(0, -0.12))
    return _png(figura)


def grafica_primer_intento(tasa: pd.Series) -> bytes:
    figura, eje = plt.subplots(figsize=(9, 4.2))
    barras = eje.barh(tasa.index, tasa.values, color=[COLORES.get(z, "#777") for z in tasa.index])
    eje.bar_label(barras, fmt="%.1f %%", padding=3)
    eje.set_xlim(0, 100)  # desde 0: cortar el eje exagera diferencias pequeñas
    eje.set_title("Entregas al primer intento por zona (%)", loc="left", fontweight="bold")
    eje.set_xlabel("% de paquetes entregados en el primer intento")
    return _png(figura)


def grafica_minutos_por_entrega(minutos: pd.Series) -> bytes:
    figura, eje = plt.subplots(figsize=(9, max(4.2, 0.28 * len(minutos) + 1)))

    if minutos.empty:
        eje.text(
            0.5,
            0.5,
            "Sin datos disponibles",
            ha="center",
            va="center",
            transform=eje.transAxes,
            color="gray",
        )
    else:
        eje.barh(minutos.index, minutos.values, color="#2a6fdb")
        promedio = minutos.mean()
        eje.axvline(promedio, color="gray", linestyle="--", linewidth=1)
        eje.text(
            promedio, len(minutos) - 0.4, f" promedio {promedio:.1f} min", color="gray", fontsize=8
        )

    eje.set_title("Tiempo promedio por entrega por repartidor", loc="left", fontweight="bold")
    eje.set_xlabel("Minutos entre una entrega y la siguiente")
    return _png(figura)


def grafica_fallas_por_colonia(tabla: pd.DataFrame) -> bytes:
    datos = tabla.iloc[::-1]
    figura, eje = plt.subplots(figsize=(9, max(4.2, 0.32 * len(datos) + 1)))

    if datos.empty:
        eje.text(
            0.5,
            0.5,
            "Sin datos disponibles",
            ha="center",
            va="center",
            transform=eje.transAxes,
            color="gray",
        )
    else:
        eje.barh(
            datos["colonia"], datos["fallas"], color=[COLORES.get(z, "#777") for z in datos["zona"]]
        )
        for posicion, (fallas, motivo) in enumerate(
            zip(datos["fallas"], datos["motivo_principal"], strict=True)
        ):
            eje.text(fallas, posicion, f" {fallas} · {motivo}", va="center", fontsize=8)

        eje.set_xlim(0, datos["fallas"].max() * 1.7)
        zonas = [z for z in COLORES if z in set(datos["zona"])]
        if zonas:
            eje.legend(
                handles=[Patch(color=COLORES[z], label=z) for z in zonas],
                ncol=len(zonas),
                frameon=False,
                loc="upper left",
                bbox_to_anchor=(0, -0.1),
            )

    eje.set_title(
        f"Las {len(datos)} colonias con más entregas fallidas", loc="left", fontweight="bold"
    )
    eje.set_xlabel("Entregas fallidas (el texto es el motivo más común)")
    return _png(figura)
