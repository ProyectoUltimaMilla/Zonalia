# Demostración de fallas con botones (#140)

Para la presentación, el administrador puede provocar desde la app (sección **Demo de fallas**, solo en escritorio y web) las mismas fallas de la prueba del 3 dic (`prueba-falla.md`), sin tocar las laptops.

## Escenarios

| Botón | Qué hace | Qué se debe ver | Decisión que demuestra |
| --- | --- | --- | --- |
| Partición N2-N3: *Cortar* / *Reconectar* | Pausa y reanuda el contenedor de la réplica en la máquina C | Mientras está pausado, N2 no confirma escrituras: confirmar una entrega se queda esperando. Al reconectar, todo sigue sin perder nada | ADR-002 (CP, réplica síncrona) |
| Caída de N4: *Tirar* / *Levantar* | Detiene y arranca MongoDB en la máquina A | Reportes y monitoreo sin datos; las entregas siguen | ADR-003 (la analítica no guarda nada que no se reconstruya) |
| Caída de N2: *Tirar* | Detiene la base primaria en la máquina B | En unos 15 s el vigilante promueve N3 y la app sigue funcionando | ADR-004 (testigo en N1) |

Sin botón: **tirar N1** (es el servidor de la propia API; se demuestra cerrando la laptop A) y **regresar N2** después de una promoción (arrancarlo dejaría dos primarios; se reincorpora como réplica a mano, como el 3 dic).

## Cómo está protegido

| Control | Cómo |
| --- | --- |
| Apagado por omisión | Sin `DEMO_FALLAS=activado` en el `.env` de N1, las rutas `/demo/*` responden 404 |
| Solo el administrador | `requiere_rol("admin")`; el supervisor y el repartidor reciben 403 y no ven la sección |
| Acciones fijas | La API solo acepta las acciones de cada escenario (Literal de pydantic + lista por nodo). El agente traduce cada acción a una ruta fija de la API de Docker; no ejecuta comandos de texto |
| Órdenes firmadas | HMAC-SHA256 con `DEMO_LLAVE` (fuera del repo) sobre la hora y la orden; una orden copiada deja de servir a los 30 s (`zonalia/demo/firma.py`) |
| Un solo contenedor | Cada agente solo toca el contenedor de `DEMO_CONTENEDOR` |
| Solo por la VPN | El puerto 9443 se publica en la IP de Tailscale de la máquina; la política de Tailscale y el firewall (`ZONALIA_DEMO=1` en macOS, `-Demo` en Windows) solo lo abren a la máquina A |
| Contenedor del agente | Perfil `demo` (no arranca con los nodos), disco de solo lectura, sin capacidades de Linux, `no-new-privileges` |
| Bitácora | Cada orden queda en la bitácora de accesos con el usuario, el nodo, la acción y el resultado (`evento: demo_falla`) |

El agente necesita el socket de Docker, que equivale a control total de Docker en esa máquina. Por eso solo se levanta el día de la presentación y se apaga al terminar.

## El día de la presentación

1. Generar una llave y ponerla igual en el `.env` de las 3 máquinas: `python -c "import secrets; print(secrets.token_urlsafe(32))"` → `DEMO_LLAVE=...`.
2. En cada máquina, en su `.env`: `DEMO_CONTENEDOR` y `DEMO_IP_PUBLICACION` (A: `zonalia-mongo-1` y `127.0.0.1`; B: `zonalia-db-1` y `100.64.0.2`; C: `zonalia-db-replica-1` y `100.64.0.3`). En A, además, `DEMO_FALLAS=activado`.
3. Firewall con el puerto de la demo: en B `sudo ZONALIA_DEMO=1 sh infra/firewall/nodo-macos.sh N2`; en C `nodo-windows.ps1 -Nodo N3 -Demo`. Pegar la política de Tailscale con la regla del 9443.
4. Levantar el agente junto con el nodo: `docker compose --profile n2 --profile demo up -d` (n3 en C; `--profile n1 --profile n4 --profile demo` en A, que también reinicia la API con la variable nueva). En A, después, `docker compose restart nginx`: al recrearse la API cambia su IP interna y nginx respondería 502 hasta reiniciarse.
5. Al terminar: `docker compose --profile demo down` en cada máquina (o `docker compose stop agente-demo`), `DEMO_FALLAS=apagado`, quitar la regla del 9443 de la política y volver a aplicar el firewall sin la opción de demo. En A, `docker compose --profile n1 --profile n4 up -d` y `docker compose restart nginx` para que la API tome el cambio.

## Pruebas

`servicios/tests/test_demo.py` (12): firma vigente y vencida, 404 apagado, 403 a otros roles, acciones fuera del escenario (409 y 422), agente caído (502), bitácora, y el cliente de la API hablando con un agente real en un puerto local. `app/test/demo_fallas_test.dart` (4): confirmación antes de cada orden, demo apagada, no sale en el teléfono ni al supervisor. El agente también se probó contra Docker real: pausar, reanudar, detener y arrancar un contenedor, y rechazo de una llave equivocada.
