# VPN de Zonalia con Tailscale (#18)

Los nodos se comunican solo por esta VPN. La base primaria y la réplica publican el puerto 5432 únicamente en la IP de Tailscale de su máquina; MongoDB no se publica fuera de su máquina.

## Por qué Tailscale y no WireGuard a mano

La primera versión (PR #76) armaba una malla de WireGuard escrita a mano: cada laptop necesitaba la IP de las otras en la red local (`Endpoint`). En la red de la universidad esa IP cambia cada pocos minutos (DHCP) y además la red no deja que las laptops se hablen directo, así que la malla se rompía sola.

Tailscale usa el mismo cifrado (WireGuard), pero:

| Problema con WireGuard a mano | Cómo lo resuelve Tailscale |
| --- | --- |
| Cada cambio de IP de la red obliga a editar los `Endpoint` de los demás | Cada máquina tiene una IP de Tailscale (`100.x`) que **no cambia** aunque cambie de red o de IP local; la documentación de Tailscale dice que solo cambia si un administrador la cambia o si se borra la máquina |
| La red de la universidad aísla a los clientes y bloquea UDP entrante | Tailscale atraviesa el NAT y, si no puede conectar directo, pasa por sus relevos (DERP), siempre cifrado de punta a punta |
| Compartir llaves públicas a mano | Cada máquina entra con su cuenta; la llave privada se genera y se queda en la máquina |
| El filtro por origen solo existía en el firewall de cada laptop | Además, la política de acceso de Tailscale (`politica-tailscale.hujson`) decide quién puede llegar a qué puerto |

Se usa el plan gratuito Personal (hasta 6 usuarios y dispositivos ilimitados, abril 2026).

## Plan de direcciones (ADR-003)

Tres máquinas para cuatro nodos: N1 y N4 comparten máquina. La razón y sus consecuencias están en el [ADR-003](../../docs/decisiones/ADR-003-nodos.md). Las IP se fijan a mano en la consola de Tailscale para que coincidan con el repositorio (certificados, `.env`, compilación de la app):

| Máquina | IP fija de Tailscale | Nodos | Qué corre | Perfiles de compose |
| --- | --- | --- | --- | --- |
| A | `100.64.0.1` | N1 Servicios y N4 Analítica | API, Nginx, vigilante, limpieza, Suricata, MongoDB, monitoreo, ETL | `n1` y `n4` |
| B | `100.64.0.2` | N2 Base primaria | PostgreSQL primario y respaldo | `n2` |
| C | `100.64.0.3` | N3 Base réplica | PostgreSQL réplica | `n3` |
| Teléfono | `100.64.0.10` | — | La app (solo habla con N1 por HTTPS) | — |
| Cliente | `100.64.0.20` | — | Laptop que no es nodo: web, app de Windows y escaneos (solo llega al 443 de N1) | — |

Qué persona hospeda cada máquina está en el ADR-003.

## Cómo se arma

1. **Arturo** crea la red (tailnet) en <https://login.tailscale.com> con su cuenta e invita al resto desde **Users → Invite users**. Cada quien entra con **su propia** cuenta, nunca con la de otro.
2. En cada máquina: instalar Tailscale (Windows: tailscale.com/download; Mac: App Store o tailscale.com/download), abrirlo e iniciar sesión.
3. **Arturo**, en la consola (**Machines**):
   - Renombra cada máquina: `zonalia-a`, `zonalia-b`, `zonalia-c`, `zonalia-tel` y `zonalia-cliente`.
   - Fija la IP de cada una: menú `⋯` de la máquina → **Edit machine IPv4…** → la IP de la tabla → **Save**.
   - Desactiva la caducidad de la llave de cada una: `⋯` → **Disable key expiry** (así no se desconectan a media prueba).
4. **Arturo** pega `politica-tailscale.hujson` en **Access controls** y guarda (sección siguiente).
5. Cada máquina comprueba con `tailscale ip -4` (debe dar su IP de la tabla) y `tailscale ping 100.64.0.X` a las otras dos.

## Política de acceso

`politica-tailscale.hujson` reemplaza la regla de "todos con todos" que Tailscale trae por omisión. Solo deja pasar:

| Origen | Destino | Puerto | Para qué |
| --- | --- | --- | --- |
| A (N1, N4) | B y C | 5432 | API, vigilante, limpieza, monitoreo y ETL hacia la base |
| B (N2) | C (N3) | 5432 | Reincorporar N2 como réplica de N3 después de una promoción (#25) |
| C (N3) | B (N2) | 5432 | La réplica recibe de N2 |
| Teléfono y cliente | A | 443 | La app y la web por HTTPS |
| A, B y C | A, B y C | 22, ping | SSH con llave (#34) y comprobar la VPN |

Lo que no está en la tabla se bloquea en la propia red de Tailscale, antes de llegar al firewall de la laptop. Es una capa más de la defensa en profundidad del [ADR-005](../../docs/decisiones/ADR-005-controles-seguridad.md).

**Partición de red para la prueba de falla (#25):** quitar de la política la regla "C → B 5432" (y la de "B → C") corta N2–N3 mientras N1 sigue viendo a los dos. Se vuelve a poner y la réplica se reconecta sola.

## Firewall de cada laptop

La regla de origen del firewall (`infra/firewall/`) es la red de Tailscale, `100.64.0.0/10`. Tailscale no necesita abrir ningún puerto de entrada: conecta hacia afuera y, si no puede directo, por sus relevos.

## Cómo agregar una máquina

1. Instalar Tailscale e iniciar sesión con una cuenta invitada a la red.
2. En la consola, renombrarla, fijar su IP (la siguiente libre, por ejemplo `100.64.0.4`), desactivar la caducidad de la llave y anotarla en la tabla de arriba y en el ADR-003.
3. Agregarla a `hosts` de `politica-tailscale.hujson` y darle solo los permisos que su nodo necesita.
4. Si va a servir HTTPS o PostgreSQL, agregar su IP a `infra/tls/crear_certificados.sh` y volver a crear los certificados.

## Limitaciones conocidas

- Tailscale depende de su servidor de coordinación para que una máquina **nueva** entre a la red o para cambiar la política. Las conexiones que ya existen siguen funcionando si ese servidor no responde.
- Si la red no deja conexión directa, el tráfico pasa por un relevo de Tailscale: sigue cifrado, pero tarda más. Con la réplica síncrona (ADR-002) eso se nota en cada escritura; el costo medido entre laptops está en `docs/bd/replicacion.md`.
- Docker Desktop publica el puerto en la IP de Tailscale solo si Tailscale ya estaba conectado al arrancar el contenedor. Si sale `cannot assign requested address`, conectar Tailscale y repetir `docker compose up -d`.
