# Seguridad

Documentación de seguridad del sistema (lineamientos IV-d). Las configuraciones viven en `infra/`; aquí va el análisis y la evidencia.

| Documento (nombre sugerido) | Contenido | Lineamiento | Issue | Responsable |
| --- | --- | --- | --- | --- |
| `riesgos.md` | Tríada CIA: activos, vulnerabilidades, amenazas, defensas, incluida la IA como riesgo | IV-d1 | #10 | Hugo |
| `marco-legal.md` | Leyes aplicables a los datos personales del sistema | Entrega 2 | #17 | Hugo |
| `bitacora-accesos.md` | Cómo se registran los accesos a la API | IV-d4 | #16 | Hugo |
| `firma-entregas.md` | Evidencia de entrega con huella SHA-256 y firma Ed25519 | IV-d5 | #27 | Jesús |
| `limpieza.md` | Plazos de conservación: anonimizar al destinatario a los 30 días y recortar la bitácora a 12 meses | Entrega 2 (LFPDPPP) | #104 | Tadeo |
| `trafico.md` | Análisis de tráfico (Wireshark o tcpdump) y bitácora de uso de red | IV-d4, d6 | #31 | Hugo |
| `inyeccion.md` | Pruebas de inyección SQL y NoSQL | IV-e3 | #37 | Hugo |
IV-d7 | #47 | Hugo |
| `dependencias.md` | Resultado de pip-audit y verificación de paquetes | IV-f3 | #48 | Tadeo |
| `controles.md` | Resumen de controles: TLS, SSH, VPN, firewall, hardening, IDS, criptografía | IV-d2, d3, d5, d6 | #18, #26, #34, #24 | Arturo y Hugo |
| [hackeo-etico.md](hackeo-etico.md) | Análisis de seguridad con OWASP ZAP y Nmap: hallazgos, controles verificados, evidencias y seguimiento del bug #121 | IV-d7 | #47 | Hugo |

## Cómo se entrega

- **Nivel de IA:** el análisis de riesgos y el marco legal son decisión del equipo; la IA solo puede listar ideas y no redacta conclusiones (5.2).
- **Prohibido subir:** contraseñas, llaves ni certificados reales. En los documentos se usan valores de ejemplo.
- **Capturas:** las que respalden cada documento van en `docs/evidencias/`.
