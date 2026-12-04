# Firewall de los nodos (#34)

Cada laptop bloquea por omisión todo lo que entra y solo abre lo que su nodo necesita. Las reglas son ACL por puerto **y por origen**: la base solo acepta conexiones que vienen de la VPN de Tailscale (`100.64.0.0/10`, [infra/vpn/README.md](../vpn/README.md)). Antes del firewall de la laptop, la política de acceso de Tailscale ya filtra quién llega a qué puerto.

## Reglas por nodo

| Máquina (ADR-003) | Nodo | Abierto a cualquiera | Abierto solo desde Tailscale | Todo lo demás |
| --- | --- | --- | --- | --- |
| A | N1 Servicios y N4 Analítica (`-Nodo N1,N4` o `N1N4`) | 443 (HTTPS), 80 (solo redirige) | 22 (SSH), ping | Bloqueado; MongoDB solo escucha en `127.0.0.1` |
| B | N2 Base primaria | Nada | 5432 (PostgreSQL), 22, ping | Bloqueado |
| C | N3 Base réplica | Nada | 5432, 22, ping | Bloqueado |

Tailscale no necesita un puerto de entrada: conecta hacia afuera y, si la red no deja conexión directa, pasa por sus relevos.

## NAT

Los servicios corren en contenedores con IP privada de Docker; ningún contenedor está expuesto directo. Docker hace la traducción de direcciones (NAT de destino): solo los puertos que `compose.yaml` publica llegan a un contenedor, en N2 y N3 el 5432 se publica en la IP de Tailscale de la máquina (`IP_PUBLICACION_DB`), no en la red local, y MongoDB (N4) se publica solo en `127.0.0.1` porque la API de N1 está en la misma máquina. El firewall es la segunda capa: aunque alguien publique un puerto por error, sigue cerrado.

## Cómo se aplica

- **Windows** (PowerShell como administrador, desde la raíz del repo):

  ```powershell
  powershell -ExecutionPolicy Bypass -File infra\firewall\nodo-windows.ps1 -Nodo N2
  powershell -ExecutionPolicy Bypass -File infra\firewall\nodo-windows.ps1 -Nodo N1,N4   # máquina A
  ```

  Además desactiva las reglas que Docker Desktop crea por su cuenta, que abrirían cualquier puerto publicado.

- **macOS** (terminal):

  ```bash
  sudo sh infra/firewall/nodo-macos.sh N2
  sudo sh infra/firewall/nodo-macos.sh N1N4   # máquina A
  ```

  Usa `pf` en el ancla `com.apple/zonalia` y prende el firewall de aplicaciones en modo invisible. Al terminar pide una IP nueva al módem y abre una página por HTTPS: si la Mac se quedó sin red, **quita las reglas sola** y avisa.

## Lo que necesita la red de la casa (DHCP, DNS e IPv6)

Bloquear todo lo que entra no debe dejar la laptop sin internet. Por eso las reglas dejan pasar:

| Qué | Por qué |
| --- | --- |
| DHCP (UDP 67 → 68, y 547 → 546 en IPv6) | La Mac pide su IP a toda la red y le contesta el módem: para el firewall esa respuesta no es "respuesta" y la bloqueaba |
| ICMPv6 | IPv6 lo usa para encontrar al router y a los vecinos |
| DNS y páginas web | No necesitan regla: lo que sale se permite y su respuesta entra sola (`keep state`) |

El 29 nov faltaba la regla de DHCP: la Mac de Arturo funcionó un rato y, cuando le tocó renovar su IP, se quedó con una `169.254.x.x` (la que macOS se pone sola cuando el módem no le contesta) y sin internet. Windows no tiene ese problema porque trae sus propias reglas de "Redes principales" y el script no las toca.

## Cómo se quita (regresar la laptop como estaba)

| Sistema | Comando |
| --- | --- |
| macOS | `sudo sh infra/firewall/nodo-macos.sh quitar` (quita las reglas, suelta pf y pide IP nueva). Reiniciar también las quita |
| Windows | `powershell -ExecutionPolicy Bypass -File infra\firewall\nodo-windows.ps1 -Quitar` (borra las reglas de Zonalia y vuelve a activar las de Docker) |

Si la Mac ya está sin red y el script no está a la mano: `sudo pfctl -a com.apple/zonalia -F all` y luego apagar y prender el Wi-Fi.

## Cómo se comprueba

Con Nmap desde una laptop que no es nodo, primero con la IP de la red local de cada máquina (fuera de la VPN) y luego desde la máquina A por Tailscale:

```powershell
nmap -Pn -p 22,80,443,5432,27017,8000 IP_DE_LA_MAQUINA
```

Fuera de la VPN solo debe salir abierto lo de la columna "Abierto a cualquiera"; por Tailscale, además, lo de la columna "Abierto solo desde Tailscale" que la política permite a esa máquina. La evidencia va en `docs/evidencias/issue-34/`.
