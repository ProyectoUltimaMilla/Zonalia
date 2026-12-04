# ADR-005: Principales controles de seguridad

- **Fecha:** 2026-11-30
- **Estado:** Aceptada (ratificada en la prueba presencial del 3 dic)
- **Responsable:** Arturo
- **Aprobada por:** Arturo, Jesús y Tadeo en la prueba presencial del 3 dic; Hugo al revisar el PR de cierre

## Contexto

Zonalia guarda datos personales de destinatarios (nombre, teléfono, dirección) y evidencias de entrega, y corre en 4 laptops personales unidas por una VPN. El análisis de riesgos (`docs/seguridad/riesgos.md`) marca como prioridad R02 (robo de credenciales y tokens) y R04. El marco legal (`marco-legal.md`, LFPDPPP art. 19) pide medidas técnicas, administrativas y físicas.

Lo que ya existe y se midió:

- 100 000 destinatarios con teléfono y dirección cifrados (#33); la cuenta de la API no puede borrar tablas.
- API por HTTPS y base por TLS 1.3 (#26); nodos por una VPN de Tailscale con WireGuard (#18, ADR-003); Suricata con 53 636 reglas (#24).

## Alternativas consideradas

| Alternativa | A favor | En contra |
| --- | --- | --- |
| A: perímetro (firewall por nodo + VPN) y nada más | Simple | Si alguien entra a la VPN o roba un token, ve todo |
| B: defensa en profundidad: firewall con bloqueo por omisión, VPN, TLS en todo, mínimo privilegio en la base, cifrado de datos personales, IDS | Cada capa cubre la falla de otra; cada control sale de un riesgo del análisis | Más piezas que configurar en cada laptop |
| C: B más un WAF y un SIEM | Bloquea ataques web y junta todas las bitácoras | No cabe en laptops personales ni en el tiempo; Suricata ya detecta |
| Hardening medido con Lynis en todos los nodos | Un solo puntaje comparable | Lynis no corre en Windows (3 de los 4 nodos) |
| Lynis en macOS y HardeningKitty en Windows | Cada sistema con una herramienta que sí lo audita | Dos puntajes distintos |

## Decisión

Nivel de protección: Se adopta la alternativa B, defensa en profundidad mediante controles de seguridad por capas en los cuatro nodos.

Medición del hardening: Se utilizará Lynis para evaluar el hardening de N2 (Mac) y HardeningKitty para evaluar las tres laptops con Windows, registrando los resultados antes y después de la implementación de los controles.

## Justificación con datos del sistema

Se elige la defensa en profundidad porque limitar la protección al perímetro no es suficiente para una arquitectura distribuida. Si un atacante consigue ingresar a la VPN, roba credenciales o compromete un token, los controles perimetrales dejan de ser suficientes por sí solos. Por ello, se requiere protección adicional en los propios nodos, reduciendo la superficie de ataque y limitando las posibilidades de acceso, explotación y movimiento lateral.

La alternativa B permite atender el riesgo R12, relacionado con la exposición de puertos y servicios de administración, mediante la configuración de firewalls, restricción de servicios, endurecimiento de accesos y controles de seguridad en cada equipo. También contribuye a reducir la exposición ante R02 (robo de credenciales) y R04 (inyección), complementando las medidas ya implementadas, como el acceso SSH mediante llaves, la restricción de conexiones a PostgreSQL por VPN, la limitación de intentos de inicio de sesión, la revocación de usuarios y el cifrado de datos personales.

Se descarta la alternativa C debido a la complejidad de integrar, configurar y mantener un WAF y un SIEM en cuatro laptops personales dentro del tiempo disponible. La alternativa B permite implementar controles directamente sobre los nodos, aprovechando las medidas existentes y priorizando la reducción de riesgos sin introducir herramientas cuya integración y validación no podrían garantizarse en el plazo del proyecto.

Para evaluar los resultados se utilizará Lynis en N2, debido a su compatibilidad con macOS, y HardeningKitty en los tres nodos Windows, ya que Lynis no permite realizar una evaluación equivalente sobre dichos equipos. Los resultados se registrarán de forma independiente para identificar las mejoras de seguridad alcanzadas en cada sistema operativo.

## Consecuencias

- Se reduce la superficie de ataque de los nodos mediante la configuración individual de firewalls, servicios, permisos y mecanismos de acceso.
- La implementación requiere configurar y validar cada laptop de manera manual, además de mantener un script de hardening específico para Windows y los procedimientos correspondientes para macOS.
- No se contará con un WAF ni con un SIEM centralizado, por lo que la protección de la API y la correlación de eventos de seguridad tendrán limitaciones. Las bitácoras permanecerán distribuidas entre los nodos.
- Los resultados de Lynis en macOS y HardeningKitty en Windows no serán directamente comparables, ya que utilizan criterios, políticas, mecanismos de evaluación y escalas diferentes. Se utilizarán para medir mejoras dentro de cada sistema, no para establecer una clasificación entre equipos.
- Los puntajes de hardening antes y después de la implementación permitirán documentar los cambios alcanzados. La mejora de Lynis se reportará una vez obtenidos ambos resultados, evitando atribuir incrementos no medidos.
- Se contempla el riesgo de que la configuración del firewall interrumpa la conectividad de un nodo. Para reducir el impacto de este escenario, el script dispone de un mecanismo de retirada automática de los cambios, permitiendo recuperar la conectividad ante una configuración que provoque aislamiento de la red.
