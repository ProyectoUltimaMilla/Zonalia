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
| H01 | Ausencia de CSP | /app/ | Media | [#121](https://github.com/ProyectoUltimaMilla/Zonalia/issues/121) | Se corrige en el PR del #121 |
| H02 | Aplicación web moderna | /app/ | Informativa | — | Sin cambio: no es una vulnerabilidad |
| H03 | Comentarios sospechosos | /app/ (`index.html`) | Informativa | — | Se corrige en el PR del #121 |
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

El escaneo de los cuatro nodos dentro y fuera de la VPN se realizará durante la sesión presencial.

### Limitaciones

El escaneo de la API se realizó sin autenticación. No se verificó completamente el comportamiento interno de los endpoints protegidos. La comprobación de revocación TLS con curl se realizó en modo best-effort.

### Correcciones

| Hallazgo | Qué se cambia | Dónde | Estado |
| --- | --- | --- | --- |
| H01 | Cabecera `Content-Security-Policy` que solo permite contenido del mismo servidor | `infra/nginx/zonalia.conf.template` | PR del #121 |
| H03 | Se quitan los comentarios de la plantilla de Flutter | `app/web/index.html` | PR del #121 |

## 6. Evidencias

- [Reporte HTML de ZAP](zap/2026-12-02_zap-reporte.html)
- [Alertas de ZAP](../evidencias/issue-47/2026-12-02_issue-47_general_zap-alertas.png)
- [Escaneo activo](../evidencias/issue-47/2026-12-02_issue-47_general_zap-escaneo-activo.png)
- [Encabezados HTTP](../evidencias/issue-47/2026-12-02_issue-47_cabeceras-http.txt)
- [Versión de Nmap](../evidencias/issue-47/2026-12-02_issue-47_nmap-version.txt)