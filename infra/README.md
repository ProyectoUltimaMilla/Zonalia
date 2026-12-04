# infra

Configuración de Nginx (HTTPS), VPN de Tailscale, firewall, hardening e IDS (lineamientos IV-d). Responsable principal: Arturo, con Hugo en IDS y monitoreo.

- VPN en el issue #18, HTTPS y TLS en el #26, firewall y hardening en el #34, Suricata en el #24, despliegue en el #44.
- Las llaves y certificados **nunca** se suben (`.gitignore` los bloquea). Aquí solo van plantillas con valores de ejemplo y su documentación.

| Carpeta | Contenido | Issue |
| --- | --- | --- |
| `nginx/` | Plantilla de Nginx: HTTP redirige y HTTPS pasa a la API | #6, #26 |
| `tls/` | Script de la CA interna y certificados (estos nunca se suben) | #26 |
| `vpn/` | Plan de direcciones de Tailscale y política de acceso | #18 |
| `ids/` | Reglas y uso de Suricata | #24 |
| `firewall/` | Reglas por nodo para Windows y macOS | #34 |
| `ssh/` | SSH solo con llave | #34 |
