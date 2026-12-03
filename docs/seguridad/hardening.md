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
| Mac de Arturo | Lynis 3 | se mide el 30 nov | se mide el 30 nov | Firewall pf, modo invisible, SSH solo con llave, FileVault |
| Laptops Windows (Jesús, Hugo, Tadeo) | HardeningKitty | se mide el 1 dic | se mide el 1 dic | Firewall, SSH solo con llave, BitLocker |

Qué nodo (N1 a N4) es cada laptop lo fija el ADR-003 el 1 dic.

Las salidas completas van en `docs/evidencias/issue-34/`.
