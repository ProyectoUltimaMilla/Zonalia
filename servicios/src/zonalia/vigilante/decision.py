"""Regla del vigilante (#25, ADR-004): cuándo promover N3 a primario.

Es una función pura (no toca la red ni la base) para poder probar cada escenario
sin apagar laptops. Participan tres nodos: N1 (testigo, donde corre el vigilante),
N2 (primario) y N3 (réplica). N3 solo se promueve si N1 y N3, por separado,
dicen que N2 se fue. Así una sola conexión rota no produce dos primarios.
"""

from dataclasses import dataclass
from enum import Enum


class Accion(Enum):
    NADA = "nada"
    ESPERAR = "esperar"
    PROMOVER_N3 = "promover_n3"
    AISLAR_N2 = "aislar_n2"


@dataclass(frozen=True)
class Observacion:
    """Lo que el vigilante vio en una revisión."""

    n1_ve_n2: bool  # N1 se pudo conectar a N2
    n3_responde: bool  # N1 se pudo conectar a N3
    n3_recibe_de_n2: bool  # N3 está en streaming desde N2 (pg_stat_wal_receiver)
    n3_es_primario: bool  # N3 ya no está en recuperación (ya se promovió)
    n2_acepta_escrituras: bool  # N2 responde y no es de solo lectura


@dataclass(frozen=True)
class Decision:
    accion: Accion
    motivo: str


def decidir(obs: Observacion, fallas_seguidas: int, fallas_para_promover: int) -> Decision:
    """Decide qué hacer. fallas_seguidas cuenta las revisiones seguidas en que N2 se fue."""
    if obs.n3_es_primario:
        if obs.n1_ve_n2 and obs.n2_acepta_escrituras:
            return Decision(
                Accion.AISLAR_N2,
                "N2 regresó como primario pero N3 ya es el primario: N2 pasa a solo lectura",
            )
        return Decision(Accion.NADA, "N3 es el primario")
    if obs.n1_ve_n2:
        if obs.n3_responde and not obs.n3_recibe_de_n2:
            return Decision(
                Accion.NADA,
                "Partición N2-N3: N1 sí ve a N2, así que N2 sigue siendo el primario y no se "
                "promueve (evita dos primarios)",
            )
        return Decision(Accion.NADA, "N2 responde")
    if not obs.n3_responde:
        return Decision(Accion.NADA, "N1 no ve a N2 ni a N3: no hay a quién promover")
    if obs.n3_recibe_de_n2:
        return Decision(
            Accion.NADA,
            "Partición N1-N2: N3 todavía recibe de N2, así que N2 está vivo y no se promueve",
        )
    if fallas_seguidas < fallas_para_promover:
        return Decision(
            Accion.ESPERAR,
            f"N1 y N3 no ven a N2 ({fallas_seguidas} de {fallas_para_promover} revisiones)",
        )
    return Decision(Accion.PROMOVER_N3, "N1 y N3 confirman que N2 no responde: se promueve N3")
