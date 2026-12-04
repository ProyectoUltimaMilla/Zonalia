# ADR-004: Replicación y elección del nuevo primario

- **Fecha:** 2026-11-29
- **Estado:** Aceptada (ratificada en la prueba presencial del 3 dic)
- **Responsable:** Arturo
- **Aprobada por:** Arturo, Jesús y Tadeo en la prueba presencial del 3 dic; Hugo al revisar el PR de cierre

## Contexto

N2 es el primario y N3 su réplica síncrona (ADR-002: postura CP, nunca se pierde un cambio confirmado). Si N2 se apaga, alguien tiene que decidir que N3 pase a primario. El peligro es promover N3 cuando N2 sigue vivo: habría **dos primarios** aceptando escrituras distintas (*split brain*) y los datos ya no se podrían juntar.

La regla se probó entre laptops en la prueba presencial del 3 dic (`docs/bd/prueba-falla.md`): con la red cortada entre N2 y N3 no promovió; con N2 apagado promovió a N3, y al regresar N2 no hubo dos primarios.

## Alternativas consideradas

| Alternativa | A favor | En contra |
| --- | --- | --- |
| A: promoción manual (una persona corre `pg_promote()` en N3) | Nadie promueve por error; fácil de explicar | Mientras nadie lo note, la API no escribe; en la demostración depende de quien esté en el teclado |
| B: N3 se promueve solo si deja de ver a N2 | Rápido; un solo script | Si solo se corta N2-N3, N3 se promueve con N2 vivo: dos primarios |
| C: vigilante en N1 como testigo: promueve N3 solo si N1 **y** N3 dejan de ver a N2 varias veces seguidas | Dos de tres nodos tienen que estar de acuerdo (mayoría); una sola conexión rota no promueve; si N2 regresa, lo pone en solo lectura | Si N1 se cae junto con N2, nadie promueve; hay que mantener un script más |
| D: herramienta externa (Patroni con etcd) | Es lo que se usa en producción | Necesita 3 nodos más de etcd y mucha configuración; no se alcanza a explicar ni a probar |

Además, qué hacer después de promover:

| Alternativa | A favor | En contra |
| --- | --- | --- |
| N3 sigue solo y en asíncrona hasta que N2 regrese como réplica | La API sigue escribiendo | Mientras N2 no vuelva, solo hay una copia de los datos |
| N3 sigue en síncrona (espera a una réplica que no existe) | Ningún cambio queda en una sola copia | Ninguna escritura se confirma hasta que N2 regrese: la API se congela |

## Decisión

- Promoción de N3: Se implementará un mecanismo de vigilancia mediante N1 como testigo. N3 será promovido únicamente cuando N1 y N3 detecten que N2 ha dejado de responder de manera consecutiva, evitando promociones ante una partición de red aislada.
- Comportamiento tras la promoción: N3 continuará operando en modo asíncrono hasta que N2 se reincorpore como réplica, permitiendo mantener la disponibilidad de la API durante la falla del primario.

## Justificación con datos del sistema

Se eligió un mecanismo de vigilancia con N1 como testigo para reducir el riesgo de split brain, uno de los escenarios más críticos en una arquitectura orientada a CP. La promoción no depende únicamente de que N3 pierda comunicación con N2, sino también de que N1 confirme la misma condición. De esta manera, una interrupción aislada de la conexión entre N2 y N3 no será suficiente para provocar una promoción, evitando que ambos nodos acepten escrituras simultáneamente.

La decisión de continuar en modo asíncrono después de la promoción representa una excepción temporal a la consistencia estricta establecida en el ADR-002. Mientras N3 opere sin una réplica síncrona, se priorizará la disponibilidad del servicio, aceptando temporalmente el riesgo de perder los últimos cambios confirmados en caso de que N3 también falle antes de recuperar la redundancia. Una vez reincorporado N2, se restablecerá la replicación para recuperar la redundancia de datos.

## Consecuencias

Se reduce el riesgo de split brain al requerir la confirmación de dos nodos para autorizar la promoción.

La API podrá continuar aceptando escrituras después de la falla de N2, evitando depender de una intervención manual para recuperar el servicio.

Durante el periodo en que N3 opere como primario sin réplica, los datos tendrán una sola copia disponible, aumentando el riesgo de pérdida ante una segunda falla.

Se requiere mantener un script de vigilancia adicional, cuya lógica deberá verificarse para garantizar que las condiciones de promoción y reincorporación sean seguras.

Si N1 y N2 fallan simultáneamente, N3 no podrá promoverse bajo este mecanismo, sacrificando disponibilidad para evitar una promoción sin respaldo de mayoría.

La reincorporación de N2 requerirá reconstruir su estado a partir de N3, ya que los cambios realizados durante su ausencia podrían dejarlo desactualizado.
