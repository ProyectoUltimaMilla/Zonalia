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

| Laptop | Nodo (ADR-003) | Herramienta | Antes | Después | Qué se cambió |
| --- | --- | --- | --- | --- | --- |
| Mac de Arturo | N2 | Lynis 3.1.8 | 70 de 100 (3 dic) | 73 de 100 (4 dic, con las reglas pf de N2 aplicadas) | Firewall pf con solo SSH, PostgreSQL y ping desde Tailscale; SSH solo con llave |
| Laptop de Jesús | N1 y N4 | HardeningKitty | 3.23 de 6 (5 dic, lista completa de 418; 87 pasan) | 3.73 de 6 (5 dic, lista completa de 418; 152 pasan) | Firewall de Windows con solo 80 y 443 abiertos (Nginx) y SSH desde Tailscale; 98 ajustes seguros de la lista oficial (lista-zonalia.csv), de los que Windows 11 Home rechazó 6 de auditoría |
| Laptop de Tadeo | N3 | HardeningKitty | No se midió | No se midió | Firewall de Windows con solo PostgreSQL y SSH desde Tailscale; SSH solo con llave |

La Mac (N2) se volvió a medir el 4 dic con el firewall pf de N2 aplicado: el índice de Lynis subió de 70 a 73, con las mismas 15 sugerencias pendientes. La laptop de N1 y N4 se midió el 5 dic con HardeningKitty 0.9.4 y la lista oficial completa (418 revisiones), antes y después de aplicar 98 ajustes que no afectan a Docker ni a WSL (Windows 11 Home rechazó 6 de auditoría avanzada, que siguen sin pasar); las salidas están en `docs/evidencias/issue-142/`. La laptop de N3 no se midió, así que para ella no se atribuye ninguna mejora de puntaje (ADR-005: no se atribuyen mejoras no medidas). Lo que sí se comprobó desde otra máquina es el efecto de los controles:

- **Firewall:** desde fuera de la VPN, la Mac (N2) y la laptop de N3 no respondieron en ningún puerto; la máquina A solo en 80 y 443 (Nginx). Desde la VPN, cada nodo solo respondió en sus puertos: 443 en A, 5432 y 22 en B (Nmap en [hackeo-etico.md](hackeo-etico.md)).
- **SSH:** desde la Mac a la laptop de N3 por Tailscale, entra con la llave y se rechaza sin ella (`Permission denied (publickey)`).

Las salidas completas están en `docs/evidencias/issue-34/`: Lynis de la Mac antes y después, reglas de pf, puertos desde fuera de la VPN y la prueba de SSH.
