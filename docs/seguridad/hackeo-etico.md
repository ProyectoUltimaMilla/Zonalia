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
| H01 | Ausencia de CSP | /app/ | Media | [#121](https://github.com/ProyectoUltimaMilla/Zonalia/issues/121) | Pendiente |
| H02 | Aplicación web moderna | Web | Informativa | — | Por revisar |
| H03 | Comentarios sospechosos | Web | Informativa | — | Por revisar |
| H04 | Directivas de control de caché | Web y API | Informativa | — | Por revisar |

### Análisis de los hallazgos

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

## 5. Pruebas y correcciones pendientes

### Nmap

El escaneo de los cuatro nodos dentro y fuera de la VPN se realizará durante la sesión presencial.

### Limitaciones

El escaneo de la API se realizó sin autenticación. No se verificó completamente el comportamiento interno de los endpoints protegidos. La comprobación de revocación TLS con curl se realizó en modo best-effort.

### Correcciones pendientes

## 6. Evidencias

- [Reporte HTML de ZAP](zap/2026-12-02_zap-reporte.html)
- [Alertas de ZAP](../evidencias/issue-47/2026-12-02_issue-47_general_zap-alertas.png)
- [Escaneo activo](../evidencias/issue-47/2026-12-02_issue-47_general_zap-escaneo-activo.png)
- [Encabezados HTTP](../evidencias/issue-47/2026-12-02_issue-47_cabeceras-http.txt)
- [Versión de Nmap](../evidencias/issue-47/2026-12-02_issue-47_nmap-version.txt)