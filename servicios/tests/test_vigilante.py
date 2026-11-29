"""Pruebas de la regla del vigilante (#25): cada escenario de falla sin apagar laptops."""

import pytest

from zonalia.vigilante.decision import Accion, Observacion, decidir

TODO_BIEN = Observacion(
    n1_ve_n2=True,
    n3_responde=True,
    n3_recibe_de_n2=True,
    n3_es_primario=False,
    n2_acepta_escrituras=True,
)
N2_APAGADO = Observacion(
    n1_ve_n2=False,
    n3_responde=True,
    n3_recibe_de_n2=False,
    n3_es_primario=False,
    n2_acepta_escrituras=False,
)


def test_todo_bien_no_hace_nada():
    assert decidir(TODO_BIEN, 0, 3).accion is Accion.NADA


def test_n2_apagado_espera_antes_de_promover():
    decision = decidir(N2_APAGADO, 1, 3)
    assert decision.accion is Accion.ESPERAR
    assert "1 de 3" in decision.motivo


def test_n2_apagado_varias_revisiones_promueve_n3():
    assert decidir(N2_APAGADO, 3, 3).accion is Accion.PROMOVER_N3


def test_particion_n2_n3_no_promueve():
    """Solo se corta N2-N3: N1 sigue viendo a N2, promover daría dos primarios."""
    particion = Observacion(True, True, False, False, True)
    decision = decidir(particion, 10, 3)
    assert decision.accion is Accion.NADA
    assert "dos primarios" in decision.motivo


def test_particion_n1_n2_no_promueve():
    """N1 no ve a N2, pero N3 sigue recibiendo de él: N2 está vivo."""
    particion = Observacion(False, True, True, False, False)
    assert decidir(particion, 10, 3).accion is Accion.NADA


def test_sin_n3_no_hay_a_quien_promover():
    solo_n1 = Observacion(False, False, False, False, False)
    assert decidir(solo_n1, 10, 3).accion is Accion.NADA


@pytest.mark.parametrize("n2_escribe, esperado", [(True, Accion.AISLAR_N2), (False, Accion.NADA)])
def test_n2_regresa_despues_de_promover(n2_escribe, esperado):
    """Si N2 vuelve como primario cuando N3 ya lo es, se aísla para no tener dos primarios."""
    regreso = Observacion(True, True, False, True, n2_escribe)
    assert decidir(regreso, 0, 3).accion is esperado
