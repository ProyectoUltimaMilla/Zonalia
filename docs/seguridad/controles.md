# Resumen de controles de seguridad

Mapa de todos los controles de Zonalia: qué protege cada uno, dónde está configurado y dónde está la prueba. Cada fila lleva al documento que lo explica a fondo. La elección de los controles principales y sus alternativas está en el [ADR-005](../decisiones/ADR-005-controles-seguridad.md).

## Comunicaciones seguras (IV-d2)

| Control | Qué protege | Dónde se configura | Evidencia |
| --- | --- | --- | --- |
| HTTPS con TLS 1.2 o 1.3 y certificados de una CA interna | Que nadie lea ni cambie lo que viaja entre la app y la API | `infra/nginx/zonalia.conf.template`, `infra/tls/` | `docs/evidencias/issue-26/`, [trafico.md](trafico.md) |
| TLS entre la API y PostgreSQL (`verify-full`) | Que la API hable con la base verdadera y cifrado | `db/replicacion/tls.sh`, `db/replicacion/pg_hba.conf` | `docs/evidencias/issue-26/` |
| SSH solo con llave, sin root, 3 intentos | Administración remota de los nodos | `infra/ssh/sshd_zonalia.conf`, `infra/ssh/README.md` | `docs/evidencias/issue-34/` |
| VPN de Tailscale (WireGuard) con IP fijas `100.64.0.x` y política de acceso por puerto | Que los nodos solo se hablen por un túnel cifrado y cada máquina llegue solo a los puertos que necesita | `infra/vpn/` | `docs/evidencias/issue-18/` |

## Red protegida y control de acceso (IV-d3)

| Control | Qué protege | Dónde se configura | Evidencia |
| --- | --- | --- | --- |
| Firewall por nodo con ACL por puerto y por origen | Solo el 443 de N1 queda abierto; la base solo desde Tailscale y MongoDB solo dentro de su máquina | `infra/firewall/` | `docs/evidencias/issue-34/` |
| NAT de Docker | Ningún contenedor queda expuesto directo; solo los puertos publicados | `compose.yaml` (`ports`) | [infra/firewall/README.md](../../infra/firewall/README.md) |
| Roles en la API (admin, supervisor, repartidor) con JWT | Que cada quien solo haga lo de su rol (403 si no) | `servicios/src/zonalia/api/seguridad.py` | Pruebas `test_auth.py`, `test_usuarios.py` |
| Token inválido al desactivar una cuenta | Que una cuenta dada de baja ya no entre | `servicios/src/zonalia/api/seguridad.py` (#96) | `docs/evidencias/issue-96/` |
| Límite de intentos de login (API y Nginx) | Fuerza bruta | `servicios/src/zonalia/api/limite_intentos.py`, Nginx `limit_req` (#95) | `docs/evidencias/issue-95/` |
| CORS solo para el origen de la web | Que otra página no use la sesión del usuario | `CORS_ORIGENES` del `.env` | `docs/evidencias/issue-95/` |
| Roles de la base con mínimo privilegio | La API no puede borrar ni cambiar tablas; análisis no lee datos personales | `db/esquema/009_roles.sql` | `docs/evidencias/issue-33/`, [seguridad-bd.md](../bd/seguridad-bd.md) |
| Política de contenido (CSP) en la web | Que el navegador no ejecute scripts de otro lado (XSS) | `infra/nginx/zonalia.conf.template` (#121) | [hackeo-etico.md](hackeo-etico.md) |

## Bitácoras (IV-d4)

| Control | Qué registra | Dónde | Documento |
| --- | --- | --- | --- |
| Bitácora de accesos de la API | Quién, qué ruta, código, IP real y duración; logins fallidos | `servicios/src/zonalia/api/bitacora_accesos.py` | [bitacora-accesos.md](bitacora-accesos.md) |
| Suricata `fast.log` y `eve.json` | Alertas y conexiones que llegan a N1 | `infra/ids/` | [trafico.md](trafico.md) |
| `log_connections` de PostgreSQL | Cada conexión a la base | `db/replicacion/tls.sh` | [infra/tls/README.md](../../infra/tls/README.md) |

## Criptografía (IV-d5)

| Control | Para qué | Dónde | Documento |
| --- | --- | --- | --- |
| Argon2 para contraseñas | Solo se guarda el hash; la contraseña nunca | `servicios/src/zonalia/api/seguridad.py` | Pruebas `test_auth.py`; [riesgos.md](riesgos.md) |
| AES-256 (pgcrypto) para teléfono y dirección | Cifrado en reposo con llave fuera de la base | `db/esquema/008_cifrado.sql` | [seguridad-bd.md](../bd/seguridad-bd.md) |
| SHA-256 y firma Ed25519 de la foto de entrega | Probar que la evidencia no cambió | `servicios/src/zonalia/api/firma.py` | [firma-entregas.md](firma-entregas.md) |
| Enmascaramiento y seudónimos | El análisis no ve a las personas | Vista `destinatario_enmascarado` | [seguridad-bd.md](../bd/seguridad-bd.md) |
| Limpieza a los 30 días y bitácora a 12 meses | Guardar datos personales solo lo necesario | `servicios/src/zonalia/limpieza/` | [limpieza.md](limpieza.md) |

## Endurecimiento, IDS y análisis de tráfico (IV-d6)

| Control | Qué hace | Dónde | Documento |
| --- | --- | --- | --- |
| Hardening de cada laptop (Lynis en macOS, HardeningKitty en Windows) | Medir y mejorar la configuración del sistema | `docs/seguridad/hardening.md` | [hardening.md](hardening.md) |
| IDS Suricata en N1 con 6 reglas propias | Detectar sqlmap, Nmap, login por HTTP, fuerza bruta e inyección | `infra/ids/zonalia.rules` | [trafico.md](trafico.md) |
| Análisis de tráfico con tcpdump y Wireshark | Comprobar que HTTPS oculta la contraseña | `docs/evidencias/issue-31/` | [trafico.md](trafico.md) |

## Pruebas de ataque (IV-d7 y IV-e3)

| Prueba | Resultado | Documento |
| --- | --- | --- |
| Inyección SQL y NoSQL contra la API | Bloqueada por consultas con parámetros y validación | [inyeccion.md](inyeccion.md) |
| OWASP ZAP contra la web y la API | 1 hallazgo medio (sin CSP), corregido en el #121 | [hackeo-etico.md](hackeo-etico.md) |
| Nmap a los 4 nodos, fuera y dentro de la VPN | Solo responden los puertos de cada nodo; sin hallazgos nuevos | [hackeo-etico.md](hackeo-etico.md) |

## Lo que no se sube nunca

`.gitignore` bloquea `.env`, llaves (`*.key`, `*.pem`, `id_*`), certificados (`*.crt`, `infra/tls/certs/`), configuraciones de VPN y llaves de firma de Android. La revisión del 2 dic buscó en toda la historia del repositorio llaves, certificados, tokens y archivos `.env`, y no encontró ninguno.
