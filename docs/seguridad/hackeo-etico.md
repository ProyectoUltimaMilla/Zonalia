# Hackeo ético de Zonalia (#47)

**Responsable:** Hugo Vázquez Hernández  
**Fecha:** 2026-12-02

## 1. Alcance

- Entorno: Docker Compose, perfil local.
- Aplicación web: https://localhost:8443/app/
- API REST: https://localhost:8443/
- Especificación: /openapi.json
- Datos utilizados: sintéticos.

## 2. Herramientas

| Herramienta | Versión | Uso |
| --- | --- | --- |
| OWASP ZAP | 2.17.1 | Análisis de seguridad web y API REST |
| Nmap | 7.993 | Descubrimiento de puertos y servicios |
| Npcap | 1.90 | Captura de paquetes |
| curl | — | Verificación de encabezados HTTP |

## 3. Resultados del escaneo

- Escaneo activo: 100 % completado.
- Peticiones del escaneo activo de la API: 4860.
- Alertas altas: 0.
- Alertas medias: 1.
- Alertas bajas: 0.
- Tipos de alertas informativas: 3.

### Hallazgos

| ID | Hallazgo | Dónde | Severidad según ZAP | Issue | Estado |
| --- | --- | --- | --- | --- | --- |
| H01 | Ausencia de CSP | /app/ | Media | [#121](https://github.com/ProyectoUltimaMilla/Zonalia/issues/121) | Corregido (#121) |
| H02 | Aplicación web moderna | /app/ | Informativa | — | Sin cambio: no es una vulnerabilidad |
| H03 | Comentarios sospechosos | /app/ (`index.html`) | Informativa | — | Corregido (#121) |
| H04 | Directivas de control de caché | Web y API | Informativa | — | Aceptado, con la razón abajo |

### Análisis de los hallazgos

- **H01, ausencia de CSP.** Sin la cabecera `Content-Security-Policy`, el navegador ejecuta cualquier script que llegue dentro de la página. Si alguien lograra meter HTML o JavaScript en algo que la web muestra (por ejemplo, el nombre de un destinatario en un manifiesto), se ejecutaría con la sesión del usuario (XSS). ZAP la marca como media y no alta porque no encontró una inyección que la aproveche: Flutter dibuja el texto en un lienzo y no lo interpreta como HTML. Se corrige en Nginx, solo para `/app/` (#121).
- **H02, aplicación web moderna.** ZAP avisa que la página casi no tiene enlaces y que todo lo dibuja un script (`flutter_bootstrap.js`). Así funciona Flutter web; no es una falla. Solo significa que el rastreo normal de ZAP no recorre las pantallas, por eso la API se escaneó aparte con su especificación (`/openapi.json`).
- **H03, comentarios sospechosos.** Las palabras que ZAP marca (`user`, `from`) vienen de los comentarios en inglés que trae la plantilla de Flutter en `app/web/index.html`. No revelan contraseñas ni rutas internas, pero dicen qué tecnología usa la web, así que se quitan.
- **H04, control de caché.** Los archivos de la web no mandan `Cache-Control`. Son el código compilado de la app y no tienen datos personales; los datos llegan por la API, siempre con el token. Las gráficas de reportes ya mandan `Cache-Control: private, max-age=600` (solo el navegador del usuario las guarda, 10 minutos). Se acepta con esa razón.

## 4. Controles de seguridad observados

| Control | Evidencia observada |
| --- | --- |
| Autenticación | Respuestas HTTP 401 |
| Limitación de peticiones | Respuestas HTTP 429 en /auth/login |
| HSTS | max-age=31536000 |
| X-Content-Type-Options | nosniff |
| X-Frame-Options | DENY |
| HTTPS | Conexión mediante TLS en el puerto 8443 |

### Interpretación de los resultados

No se reporta ninguna alerta alta, además se comprobó que en caso de no contar con el token no se muestran resultados

## 5. Pruebas y correcciones pendientes

### Nmap

Se hizo en la prueba presencial del 3 dic. Hugo no estuvo, así que Tadeo escaneó desde la máquina C y Arturo revisó la laptop de N3 desde la Mac.

| Desde | Hacia | Qué respondió | ¿Es lo esperado? |
| --- | --- | --- | --- |
| Fuera de la VPN (red local) | Máquina A (N1 y N4) | 80 y 443 (Nginx); lo demás filtrado | Sí: es el único punto de entrada |
| Fuera de la VPN | Máquina B (N2) | Nada; todos los puertos filtrados | Sí |
| Fuera de la VPN | Máquina C (N3) | Nada; los 6 puertos del sistema sin respuesta | Sí |
| Dentro de la VPN | Máquina A | 443 | Sí |
| Dentro de la VPN | Máquina B | 5432 y 22 | Sí: réplica y administración por SSH |
| Dentro de la VPN | Máquina C (N3) | No se escaneó con Nmap porque el escaneo se lanzó desde esa misma máquina. Desde la Mac, SSH entró con llave y rechazó sin llave ([evidencia](../evidencias/issue-34/2026-12-03_issue-34_n3_ssh.txt)), y la réplica llegó por 5432 ([evidencia](../evidencias/issue-19/2026-12-03_issue-19_n2_estado-sincrona.txt)) | Sí, comprobado sin Nmap |

No apareció ningún puerto abierto que no estuviera previsto, así que no hay hallazgos nuevos.

### Limitaciones

El escaneo de la API se realizó sin autenticación. No se verificó completamente el comportamiento interno de los endpoints protegidos. La comprobación de revocación TLS con curl se realizó en modo best-effort.

### Correcciones

| Hallazgo | Qué se cambia | Dónde | Estado |
| --- | --- | --- | --- |
| H01 | Cabecera `Content-Security-Policy` que solo permite contenido del mismo servidor | `infra/nginx/zonalia.conf.template` | Corregido; verificado con ZAP |
| H03 | Se quitan los comentarios de la plantilla de Flutter | `app/web/index.html` | Corregido; verificado con ZAP |

## 6. Evidencias

- [Reporte HTML de ZAP](zap/2026-12-02_zap-reporte.html)
- [Alertas de ZAP](../evidencias/issue-47/2026-12-02_issue-47_general_zap-alertas.png)
- [Escaneo activo](../evidencias/issue-47/2026-12-02_issue-47_general_zap-escaneo-activo.png)
- [Encabezados HTTP](../evidencias/issue-47/2026-12-02_issue-47_cabeceras-http.txt)
- [Versión de Nmap](../evidencias/issue-47/2026-12-02_issue-47_nmap-version.txt)

## 7. Verificación después de corregir (#121)

Se repitió el escaneo pasivo de ZAP (`zap-baseline.py`, imagen `zaproxy/zap-stable`) contra `https://localhost/app/` en la Mac de Arturo, con la política puesta y la web compilada con `--no-web-resources-cdn`. Resultado: 0 fallas, 62 reglas pasan y 6 avisos.

| Alerta de ZAP | Antes | Después |
| --- | --- | --- |
| Content Security Policy (CSP) Header Not Set [10038] | Media | Ya no aparece |
| Information Disclosure - Suspicious Comments [10027] | Informativa | Ya no aparece |
| CSP: style-src unsafe-inline [10055] | No aplicaba | Nueva, media. Riesgo aceptado: Flutter crea estilos en la página al arrancar y sin `'unsafe-inline'` la app no se dibuja. Los scripts siguen limitados a este servidor, que es lo que evita un XSS |
| Re-examine Cache-control Directives [10015] | Informativa | Sigue. La web ahora manda `Cache-Control: no-cache` (el navegador pregunta si hay versión nueva); ZAP pide `no-store`, que obligaría a bajar la app completa en cada visita. Aceptado: los archivos no tienen datos personales |
| Storable and Cacheable Content [10049] | No salió en el primer escaneo | Informativa. Son los archivos compilados de la app (scripts, fuentes, iconos), sin datos personales; los datos llegan por la API con token. Aceptado |
| Permissions Policy Header Not Set [10063] | No salió en el primer escaneo | Baja. La cabecera limitaría cámara, micrófono y ubicación; la app del repartidor usa cámara y ubicación, así que se deja como mejora para después de la entrega |
| Cross-Origin-Embedder-Policy Header Missing or Invalid [90004] | No salió en el primer escaneo | Baja. Solo hace falta para funciones del navegador que la app no usa (memoria compartida entre hilos). Aceptado |
| Modern Web Application [10109] | Informativa | Sigue; no es una falla |

Las alertas 10049, 10063 y 90004 no salieron en el primer escaneo, que se hizo con ZAP de escritorio; el de ahora usa las reglas del baseline. Ninguna es media ni alta.

La revisión en el navegador (iniciar sesión y abrir reportes sin bloqueos de CSP en la consola) se hizo al revisar el PR del #121.

- [Cabeceras después del cambio](../evidencias/issue-121/2026-12-02_issue-121_local_cabeceras.txt)
- [Resultado de ZAP después del cambio](../evidencias/issue-121/2026-12-02_issue-121_local_zap-baseline.txt)
