"""Vigilante de la base (#25): corre en N1 y promueve N3 si N2 se cae.

Uso:  python -m zonalia.vigilante            revisa cada VIGILANTE_SEGUNDOS
      python -m zonalia.vigilante --una-vez  una sola revisión (para probar)
"""

import argparse
import json
import logging
import os
import time
from datetime import UTC, datetime

import psycopg

from zonalia.vigilante.decision import Accion, Decision, Observacion, decidir

bitacora = logging.getLogger("zonalia.vigilante")


def conninfo(host: str) -> str:
    """Conexión con la cuenta del vigilante (010_vigilante.sql), por TLS y con espera corta."""
    return psycopg.conninfo.make_conninfo(
        host=host,
        dbname=os.environ.get("POSTGRES_DB", "zonalia"),
        user=os.environ.get("VIGILANTE_USER", ""),
        password=os.environ.get("VIGILANTE_PASSWORD", ""),
        connect_timeout=int(os.environ.get("VIGILANTE_TIMEOUT", "3")),
        sslmode=os.environ.get("POSTGRES_SSLMODE", "prefer"),
        sslrootcert=os.environ.get("POSTGRES_SSLROOTCERT") or None,
    )


def consultar(host: str, sql: str) -> tuple | None:
    """Corre una consulta en un nodo. None si el nodo no responde."""
    try:
        with psycopg.connect(conninfo(host), autocommit=True) as conexion:
            return conexion.execute(sql).fetchone()
    except psycopg.OperationalError:
        return None


def observar(n2: str, n3: str) -> Observacion:
    estado_n2 = consultar(
        n2, "SELECT pg_is_in_recovery(), current_setting('transaction_read_only')"
    )
    estado_n3 = consultar(
        n3,
        "SELECT pg_is_in_recovery(), "
        "EXISTS (SELECT 1 FROM pg_stat_wal_receiver WHERE status = 'streaming')",
    )
    return Observacion(
        n1_ve_n2=estado_n2 is not None,
        n3_responde=estado_n3 is not None,
        n3_recibe_de_n2=bool(estado_n3 and estado_n3[1]),
        n3_es_primario=bool(estado_n3 and not estado_n3[0]),
        n2_acepta_escrituras=bool(estado_n2 and not estado_n2[0] and estado_n2[1] == "off"),
    )


def promover_n3(n3: str) -> None:
    """Promueve N3 y deja el directorio de fragmentos apuntando a él."""
    with psycopg.connect(conninfo(n3), autocommit=True) as conexion:
        conexion.execute("SELECT pg_promote(true, 60)")
        conexion.execute(
            "UPDATE directorio_fragmentos "
            "SET nodo_primario = 'n3', nodo_replica = NULL, actualizado_en = now()"
        )


def aislar_n2(n2: str) -> None:
    """Pone a N2 en solo lectura: la API (target_session_attrs=read-write) ya no lo elige."""
    with psycopg.connect(conninfo(n2), autocommit=True) as conexion:
        conexion.execute("ALTER SYSTEM SET default_transaction_read_only = on")
        conexion.execute("SELECT pg_reload_conf()")


def registrar(obs: Observacion, decision: Decision) -> None:
    linea = {
        "hora": datetime.now(UTC).isoformat(timespec="seconds"),
        "accion": decision.accion.value,
        "motivo": decision.motivo,
        **obs.__dict__,
    }
    nivel = logging.INFO if decision.accion in (Accion.NADA, Accion.ESPERAR) else logging.WARNING
    bitacora.log(nivel, json.dumps(linea, ensure_ascii=False))


def main(argumentos: list[str] | None = None) -> None:  # pragma: no cover
    parser = argparse.ArgumentParser(description="Vigilante de la base de Zonalia")
    parser.add_argument("--una-vez", action="store_true")
    args = parser.parse_args(argumentos)
    logging.basicConfig(level=logging.INFO, format="%(message)s")

    n2 = os.environ.get("VIGILANTE_N2", "100.64.0.2")
    n3 = os.environ.get("VIGILANTE_N3", "100.64.0.3")
    segundos = int(os.environ.get("VIGILANTE_SEGUNDOS", "5"))
    fallas_para_promover = int(os.environ.get("VIGILANTE_FALLAS", "3"))
    fallas = 0
    while True:
        obs = observar(n2, n3)
        fallas = fallas + 1 if not obs.n1_ve_n2 and not obs.n3_recibe_de_n2 else 0
        decision = decidir(obs, fallas, fallas_para_promover)
        registrar(obs, decision)
        if decision.accion is Accion.PROMOVER_N3:
            promover_n3(n3)
        elif decision.accion is Accion.AISLAR_N2:
            aislar_n2(n2)
        if args.una_vez:
            return
        time.sleep(segundos)


if __name__ == "__main__":  # pragma: no cover
    main()
