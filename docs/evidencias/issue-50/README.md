# Issue #50 — Pruebas funcionales multiplataforma

## Información general

- **Responsable:** Hugo Vázquez Hernández.
- **Fecha:** 02/12/2026.
- **Proyecto:** Zonalia.
- **Rama:** `test/50-pruebas-funcionales`.
- **Entorno:** Flutter, Docker Compose, PostgreSQL, MongoDB y API mediante HTTPS.

## 1. Pruebas funcionales Web

| Prueba | Resultado | Evidencia |
|---|---|---|
| Acceso como administrador | Aprobado | `2026-12-02_issue-50_web_panel-admin.png` |
| Consulta de usuarios | Aprobado | `2026-12-02_issue-50_web_lista-usuarios.png` |
| Alta de usuario | Aprobado | `2026-12-02_issue-50_web_alta-usuario.png` |
| Acceso como supervisor | Aprobado | `2026-12-02_issue-50_web_panel-supervisor.png` |
| Consulta de paquetes | Aprobado | `2026-12-02_issue-50_web_lista-paquetes.png` |
| Asignación de paquetes | Aprobado | `2026-12-02_issue-50_web_asignacion-paquete.png` |
| Consulta de reportes | Falló sin datos en MongoDB; corregido en el PR #123 (ya en `main`) | `2026-12-02_issue-50_web_reportes-error.png` (antes de la corrección) |
| Acceso como repartidor | Aprobado | `2026-12-02_issue-50_web_panel-repartidor.png` |
| Inicio de ruta | Aprobado | `2026-12-02_issue-50_web_inicio-ruta.png` |
| Consulta del detalle del paquete | Aprobado | `2026-12-02_issue-50_web_detalle-paquete.png` |
| Formulario de entrega con foto | Aprobado | `2026-12-02_issue-50_web_formulario-entrega.png` |
| Confirmación de entrega | Aprobado | `2026-12-02_issue-50_web_entrega-confirmada.png` |
| Persistencia en MongoDB | Aprobado | `2026-12-02_issue-50_web_almacenamiento-foto.png` |
| Integridad de evidencia fotográfica | Aprobado | Respuesta de la API en la sección 5 |
| Adaptación a pantalla móvil | Aprobado en panel de Inicio | `2026-12-02_issue-50_web_responsive-movil.png` |
| Visualización del monitoreo | Parcial: interfaz disponible, conectividad pendiente | `2026-12-02_issue-50_web_panel-admin.png` |

## 2. Pruebas en Windows nativo

Se realizó una prueba de humo para comprobar el funcionamiento preliminar de Zonalia como aplicación nativa de Windows.

**Resultado:** funcionamiento confirmado por el responsable de las pruebas.

**Limitación:** en esta prueba no se recopilaron capturas; las de Windows llegan en el PR que cierra el #50.

## 3. Pruebas en Android

Se hacen con la API local y un teléfono conectado por USB; las evidencias llegan en el PR que cierra el #50.

## 4. Defectos encontrados y correcciones

Durante las pruebas Web se identificaron dos errores en el componente de analítica:

- AttributeError de pandas al procesar entregas vacías.
- ValueError de Matplotlib al calcular límites de ejes sin incidencias.

Con autorización de Arturo, se corrigieron ambos defectos en la rama `fix/reportes-sin-datos`.

**Commit de corrección:** `a340b0d`.

La validación de la corrección obtuvo:

- 210 pruebas de Python aprobadas.
- 4 nuevas pruebas de regresión aprobadas.
- 3 pruebas omitidas.
- 8 advertencias preexistentes.
- Ruff Check y Format aprobados.
- Cuatro reportes renderizados correctamente en Web.

Las pruebas posteriores a la corrección utilizaron la imagen Docker de la API reconstruida con dichos cambios. La corrección se integró a `main` en el PR #123.

## 5. Validación de seguridad

Se confirmó la entrega del paquete con ID 99860, correspondiente a la entrega 99811.

La consulta al endpoint `/entregas/99811/verificacion` devolvió HTTP 200 y los siguientes resultados:

```json
{
  "tiene_foto": true,
  "foto_integra": true,
  "firma_valida": true
}
```

Se verificó la asociación de la fotografía con la entrega, su integridad mediante SHA-256 y la firma Ed25519 de su huella.
