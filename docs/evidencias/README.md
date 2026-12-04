# Evidencias

Capturas, salidas de comandos y videos que prueban que el sistema funciona (lineamientos IV-c7, IX-e y 5.4-3): pruebas en Android, web y escritorio, prueba de falla y seguridad.

## Índice

Cada carpeta es de un issue. La explicación de lo que se ve está en el documento de la última columna.

| Carpeta | Qué prueba | Dónde se explica |
| --- | --- | --- |
| `issue-12/` | Particiones por zona, directorio de fragmentos y plan de ejecución | [docs/bd/fragmentacion.md](../bd/fragmentacion.md) |
| `issue-18/` | VPN de Tailscale entre las 3 máquinas (IP fijas y ping) | [infra/vpn/README.md](../../infra/vpn/README.md) |
| `issue-19/` | Réplica N2 → N3: ensayo en una laptop y réplica síncrona entre laptops | [docs/bd/replicacion.md](../bd/replicacion.md) |
| `issue-25/` | Prueba de falla entre laptops: N2 queda en solo lectura después de la promoción | [docs/bd/prueba-falla.md](../bd/prueba-falla.md) |
| `issue-26/` | HTTPS en Nginx y TLS hacia PostgreSQL | [infra/tls/README.md](../../infra/tls/README.md) |
| `issue-27/` | Entrega con foto, huella SHA-256 y firma Ed25519 | [docs/seguridad/firma-entregas.md](../seguridad/firma-entregas.md) |
| `issue-29/` | ETL a MongoDB y conteos | [docs/bd/mongodb.md](../bd/mongodb.md) |
| `issue-30/` | Importación de manifiestos sin duplicados | [servicios/README.md](../../servicios/README.md) |
| `issue-31/` | Tráfico en claro contra HTTPS (captura de Wireshark) | [docs/seguridad/trafico.md](../seguridad/trafico.md) |
| `issue-32/` | Monitoreo de nodos: todos arriba, N2 caído y recuperado | [docs/bd/monitoreo-respaldos.md](../bd/monitoreo-respaldos.md) |
| `issue-33/` | Roles de la base, cifrado y enmascaramiento | [docs/bd/seguridad-bd.md](../bd/seguridad-bd.md) |
| `issue-34/` | Firewall, SSH solo con llave, hardening y Nmap | [docs/seguridad/hardening.md](../seguridad/hardening.md), [infra/firewall/README.md](../../infra/firewall/README.md) |
| `issue-35/` | Flujo del repartidor en Windows y en Android | [issue-50/README.md](issue-50/README.md) |
| `issue-37/` | Inyección SQL y NoSQL antes y después del arreglo | [docs/seguridad/inyeccion.md](../seguridad/inyeccion.md) |
| `issue-38/` | Pantalla de usuarios en web y Windows | [issue-50/README.md](issue-50/README.md) |
| `issue-39/` | Respaldo y restauración de PostgreSQL y MongoDB | [docs/bd/monitoreo-respaldos.md](../bd/monitoreo-respaldos.md) |
| `issue-41/` | Cola de confirmaciones sin señal y envío de una sola vez | [issue-50/README.md](issue-50/README.md) |
| `issue-43/` | Pantalla de monitoreo por rol | [issue-50/README.md](issue-50/README.md) |
| `issue-45/` | Documentación de la API en `/docs` | [docs/api/README.md](../api/README.md) |
| `issue-46/` | APK instalada y `.exe` de release | [README.md](../../README.md#la-app-en-android-y-windows) |
| `issue-47/` | Hackeo ético: cabeceras, Nmap de versiones y OWASP ZAP | [docs/seguridad/hackeo-etico.md](../seguridad/hackeo-etico.md) |
| `issue-49/` | Cobertura de pruebas de 60 % o más | [issue-49/cobertura.md](issue-49/cobertura.md) |
| `issue-50/` | Pruebas funcionales en Android, web y Windows | [issue-50/README.md](issue-50/README.md) |
| `issue-95/` | Límite de intentos de login en la API y en Nginx | [docs/seguridad/controles.md](../seguridad/controles.md) |
| `issue-96/` | Token rechazado después de desactivar la cuenta | [docs/seguridad/controles.md](../seguridad/controles.md) |
| `issue-104/` | Limpieza de datos del destinatario a los 30 días | [docs/seguridad/limpieza.md](../seguridad/limpieza.md) |
| `issue-121/` | Política de contenido (CSP) en la web | [docs/seguridad/hackeo-etico.md](../seguridad/hackeo-etico.md) |
| `issue-126/` | Borrado de la foto de la entrega a los 30 días | [docs/seguridad/limpieza.md](../seguridad/limpieza.md) |
| `issue-129/` | La APK conecta por HTTPS con la CA dentro y la rechaza sin ella | [infra/tls/README.md](../../infra/tls/README.md) |

## Cómo se nombran

`AAAA-MM-DD_issue-N_plataforma_que-muestra.ext`

Ejemplo: `2026-12-03_issue-25_n3_nuevo-primario.txt`, `2026-12-02_issue-50_android_login.png`

Plataformas: `android`, `web`, `windows`, `escritorio`, `mac`, `local`, `n1` a `n4` (nodos), `general`.

## Reglas

- Una carpeta por issue.
- La prueba de falla del 3 dic no se grabó en video; sus evidencias son las salidas de texto de `issue-19/` e `issue-25/`. Si en el futuro se agrega un video de más de 20 MB, no se sube al repo: va al Drive del equipo y el enlace se anota en un `videos.md` en esta carpeta.
- **Prohibido:** contraseñas, tokens, IP públicas reales ni datos personales en las capturas. Se tapan antes de subirlas.
- Cada evidencia llega en el PR del issue que demuestra y se enlaza desde el documento correspondiente.
