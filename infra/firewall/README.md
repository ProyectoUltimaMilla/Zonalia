# Firewall de los nodos (#34)

Cada laptop bloquea por omisión todo lo que entra y solo abre lo que su nodo necesita. Las reglas son ACL por puerto **y por origen**: la base y MongoDB solo aceptan conexiones que vienen de la VPN (`10.10.0.0/24`).

## Reglas por nodo

| Nodo | Abierto a cualquiera | Abierto solo desde la VPN | Todo lo demás |
| --- | --- | --- | --- |
| N1 Servicios | 443 (HTTPS), 80 (solo redirige), 51820/UDP (WireGuard) | 22 (SSH), ping | Bloqueado |
| N2 Base primaria | 51820/UDP | 5432 (PostgreSQL), 22, ping | Bloqueado |
| N3 Base réplica | 51820/UDP | 5432, 22, ping | Bloqueado |
| N4 Analítica | 51820/UDP | 27017 (MongoDB), 22, ping | Bloqueado |

## NAT

Los servicios corren en contenedores con IP privada de Docker; ningún contenedor está expuesto directo. Docker hace la traducción de direcciones (NAT de destino): solo los puertos que `compose.yaml` publica llegan a un contenedor, y en N2, N3 y N4 se publican en la IP de la VPN del nodo (`IP_PUBLICACION_DB`), no en la red de la casa. El firewall es la segunda capa: aunque alguien publique un puerto por error, sigue cerrado.

## Cómo se aplica

- **Windows** (PowerShell como administrador, desde la raíz del repo):

  ```powershell
  powershell -ExecutionPolicy Bypass -File infra\firewall\nodo-windows.ps1 -Nodo N2
  ```

  Además desactiva las reglas que Docker Desktop crea por su cuenta, que abrirían cualquier puerto publicado.

- **macOS** (terminal):

  ```bash
  sudo sh infra/firewall/nodo-macos.sh N2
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

El martes 1 dic, desde **otra** laptop de la red de la casa (fuera de la VPN) y luego desde la VPN:

```powershell
nmap -Pn -p 22,80,443,5432,27017,8000 IP_DEL_NODO
```

Fuera de la VPN solo debe salir abierto lo de la columna "Abierto a cualquiera". La evidencia va en `docs/evidencias/issue-34/`.
