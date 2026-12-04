# Endurecimiento de los nodos (#34)

Qué se endureció en cada laptop que es nodo de Zonalia y cómo se midió.

## Controles

| Control | Cómo | Dónde está |
| --- | --- | --- |
| Firewall con bloqueo por omisión | ACL por puerto y origen; solo el 443 abierto al exterior en N1 | `infra/firewall/` |
| SSH solo con llave | `PasswordAuthentication no`, sin root, 3 intentos | `infra/ssh/` |
| Servicios en contenedores sin root | La API corre con el usuario `zonalia` (Dockerfile) | `servicios/Dockerfile` |
| Base con mínimo privilegio | Cuentas separadas de administración, API y análisis | `db/esquema/009_roles.sql` (#33) |
| Cifrado en tránsito | HTTPS en Nginx, TLS en PostgreSQL, Tailscale (WireGuard) entre nodos | #26, #18 |
| Cifrado en reposo | Teléfono y dirección cifrados con pgcrypto; disco con FileVault o BitLocker | #33 |
| Detección | Suricata en N1 | #24 |

## Medición antes y después

- **macOS**: Lynis (`sudo ./lynis audit system`), que da un *hardening index* de 0 a 100.
- **Windows**: Lynis no corre en Windows. Se usa HardeningKitty (auditoría de PowerShell con las recomendaciones de Microsoft y CIS), que también da un puntaje.

| Laptop | Herramienta | Antes | Después | Qué se cambió |
| --- | --- | --- | --- | --- |
| Laptop | Nodo (ADR-003) | Herramienta | Antes | Después | Qué se cambió |
| --- | --- | --- | --- | --- | --- |
| Mac de Arturo | N2 | Lynis 3 | Medido el 3 dic | No se midió | Firewall pf con solo SSH, PostgreSQL y ping desde Tailscale; SSH solo con llave |
| Laptop de Jesús | N1 y N4 | HardeningKitty | No se midió | No se midió | Firewall de Windows con solo 80 y 443 abiertos (Nginx) y SSH desde Tailscale |
| Laptop de Tadeo | N3 | HardeningKitty | No se midió | No se midió | Firewall de Windows con solo PostgreSQL y SSH desde Tailscale; SSH solo con llave |

Por falta de tiempo en la prueba presencial no se repitieron las mediciones después de aplicar los controles, así que no se atribuye ninguna mejora de puntaje (ADR-005: no se atribuyen mejoras no medidas). Lo que sí se comprobó desde otra máquina es el efecto de los controles:

- **Firewall:** desde fuera de la VPN, la Mac (N2) y la laptop de N3 no respondieron en ningún puerto; la máquina A solo en 80 y 443 (Nginx). Desde la VPN, cada nodo solo respondió en sus puertos: 443 en A, 5432 y 22 en B (Nmap en [hackeo-etico.md](hackeo-etico.md)).
- **SSH:** desde la Mac a la laptop de N3 por Tailscale, entra con la llave y se rechaza sin ella (`Permission denied (publickey)`).

Las salidas completas están en `docs/evidencias/issue-34/`: Lynis de la Mac, reglas de pf, puertos desde fuera de la VPN y la prueba de SSH.
