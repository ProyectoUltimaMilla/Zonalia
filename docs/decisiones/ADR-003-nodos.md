# ADR-003: Distribución de nodos

- **Fecha:** 2026-12-03
- **Estado:** Aceptada (ratificada en la prueba presencial del 3 dic)
- **Responsable:** Arturo
- **Aprobada por:** Arturo, Jesús y Tadeo en la prueba presencial del 3 dic; Hugo al revisar el PR de cierre

## Contexto

Zonalia tiene 4 nodos: N1 (API, Nginx, vigilante y Suricata), N2 (PostgreSQL primario), N3 (PostgreSQL réplica) y N4 (MongoDB y monitoreo). En esta etapa cada nodo corre en laptops del equipo.

El plan original eran 4 laptops unidas por una malla de WireGuard escrita a mano (#18). En la red de la universidad las IP cambian cada pocos minutos (DHCP) y la red no deja que las laptops se hablen directo: la malla se rompía cada vez que cambiaba la IP de una laptop. Por eso la VPN pasa a Tailscale, que da a cada máquina una IP fija (`100.64.0.x`) aunque cambie de red, y el despliegue se hace en **tres** laptops: una de ellas lleva dos nodos.

Restricciones que vienen de otras decisiones:

- **ADR-002:** réplica síncrona CP. N2 no confirma un cambio hasta que N3 lo tiene. Si N2 y N3 estuvieran en la misma laptop, la réplica no protegería de nada: al apagarse esa laptop se pierden los dos.
- **ADR-004:** el vigilante corre en N1 y solo promueve N3 cuando **N1 y N3** dejan de ver a N2. N1 funciona como testigo: si estuviera en la misma laptop que N2 o que N3, perder esa laptop dejaría la decisión sin testigo independiente.

## Alternativas consideradas

| Alternativa (pareja en la misma laptop) | A favor | En contra |
| --- | --- | --- |
| A: N1 y N4 juntos; N2 y N3 cada uno en su laptop | El testigo (N1), el primario (N2) y la réplica (N3) quedan en tres laptops distintas, como piden ADR-002 y ADR-004. MongoDB deja de estar expuesto a la red: la API llega por Docker dentro de la misma laptop | Si se apaga esa laptop se caen juntas la API y la analítica. El monitoreo de N4 ya no puede ver a N1 "desde fuera" |
| B: N2 y N4 juntos | La laptop de N1 solo lleva la API | Si se apaga esa laptop se van el primario y el monitoreo a la vez: nadie registra desde fuera que N2 cayó (N3 sí se promueve) |
| C: N3 y N4 juntos | Igual que B | Si se apaga esa laptop se pierden la réplica y el monitoreo; N2 se congela (ADR-002) y no hay quien lo registre |
| D: N1 con N2, N1 con N3 o N2 con N3 | — | Rompe el testigo independiente (ADR-004) o la réplica (ADR-002). Se descarta |
| Seguir con WireGuard a mano | No depende de un servicio externo | Cada cambio de IP de la red rompe la malla (lo que pasó al intentar la prueba de nodos) |

## Decisión

Se elige la **alternativa A**, con Tailscale e IP fijas:

| Máquina | IP de Tailscale | Nodos | Laptop |
| --- | --- | --- | --- |
| A | `100.64.0.1` | N1 Servicios y N4 Analítica | Jesús (Windows) |
| B | `100.64.0.2` | N2 Base primaria | Arturo (Mac) |
| C | `100.64.0.3` | N3 Base réplica | Tadeo (Windows) |
| Teléfono | `100.64.0.10` | La app en Android | Jesús |

Hugo no hospeda nodo. Su lugar en la VPN es el de cliente (`100.64.0.20`): como responsable de auditoría e IDS, hace los escaneos de Nmap desde fuera y desde la VPN sin permisos (#34, #47) y prueba la web y el escritorio (#50). En la prueba presencial del 3 dic Hugo no estuvo; los escaneos y las pruebas de cliente los hizo Tadeo desde la máquina C, con un permiso temporal en la política de Tailscale que se quitó al terminar.

## Justificación con datos del sistema

- **No se pierde ningún dato confirmado en ningún escenario de una sola laptop caída:** con la réplica síncrona (ADR-002) N3 tiene todo lo que N2 confirmó, y N2 y N3 nunca comparten laptop.
- **La promoción automática sigue siendo segura:** el vigilante de N1 está en una tercera laptop, así que "N1 y N3 no ven a N2" sigue significando que N2 cayó y no que se cortó una sola conexión (ADR-004).
- **El costo de juntar N1 y N4 es el menor de las parejas posibles:** N1 ya era el único punto de entrada de la app, así que perder su laptop ya dejaba sin servicio a los usuarios con 4 laptops. Lo que se agrega es que la analítica y el monitoreo caen con ella; ninguno de los dos guarda datos que no se puedan reconstruir (el ETL vuelve a llenar MongoDB desde PostgreSQL, `docs/bd/monitoreo-respaldos.md`).
- **Las tres laptops son las de Jesús, Arturo y Tadeo.** Por carga, la pareja N1 y N4 va en una laptop de quien ya corre más servicios del proyecto: la de Jesús, responsable de la API y la app (N1 es la API y la web). La de Arturo sigue como N2, como ya registraba el ADR-005 (Lynis en N2). La de Tadeo lleva un solo nodo, N3: la réplica solo recibe cambios y no atiende usuarios, así que es la carga más ligera, aunque es la pieza más crítica de la prueba de falla.
- **Tailscale** se elige porque la IP de cada máquina no cambia aunque cambie la red (documentación de Tailscale, "How Tailscale assigns IP addresses"), atraviesa redes que aíslan a los clientes y su política de acceso agrega un filtro por puerto antes del firewall de cada laptop (ADR-005).

## Consecuencias

- La máquina A corre `docker compose --profile n1 --profile n4`. La API llega a MongoDB por el nombre del servicio (`MONGO_HOST=mongo`) y MongoDB solo escucha en `127.0.0.1`. El monitoreo le pregunta a la API por `https://nginx`, por eso el certificado de Nginx incluye ese nombre.
- Si se apaga la laptop de N1 y N4: la app y la web quedan sin servicio y no hay reportes ni monitoreo hasta que vuelva. La base sigue completa en N2 y N3.
- El monitoreo no puede detectar la caída de su propia laptop. Eso se ve desde fuera porque la app deja de responder.
- La VPN depende de Tailscale para que una máquina nueva entre o para cambiar la política; las conexiones ya hechas siguen si su servidor no responde. Para la etapa de inversión, el mismo esquema se puede pasar a un servidor propio de coordinación o a un servidor con IP pública.
- Las IP `100.64.0.x` están en `infra/tls/crear_certificados.sh`, en `.env.example`, en `compose.yaml` y en la compilación de la app (`.github/workflows/ci.yml`). Si un día cambian, se cambian ahí y se vuelven a crear los certificados (la CA se reutiliza).
