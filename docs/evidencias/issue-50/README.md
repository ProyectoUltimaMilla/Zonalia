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
| Versión web servida por Nginx en /app/ (reportes con datos) | Aprobado | `2026-12-02_issue-50_web_reportes-nginx.png` |

## 2. Pruebas en Windows nativo

Se probó la app compilada de release (`flutter build windows --release`) contra la API local por HTTPS.

| Prueba | Resultado | Evidencia |
|---|---|---|
| Inicio de sesión | Aprobado | `2026-12-02_issue-50_windows_inicio-sesion.png` |
| Panel del supervisor | Aprobado | `2026-12-02_issue-50_windows_panel.png` |
| Reportes del supervisor con datos | Aprobado | `2026-12-02_issue-50_windows_reportes.png` |
| Ruta del repartidor | Aprobado | `2026-12-02_issue-50_windows_ruta.png` |
| Confirmar entrega con ubicación a mano | Aprobado | `2026-12-02_issue-50_windows_entrega-ubicacion.png`, `2026-12-02_issue-50_windows_entrega.png` |

La confirmación con y sin señal en Windows está en `docs/evidencias/issue-41/` (capturas del 30 nov).

## 3. Pruebas en Android

Se probó en un teléfono Android real con la APK de release, conectado a la API local por USB (`adb reverse`) y con HTTPS validado contra la CA interna.

| Prueba | Resultado | Evidencia |
|---|---|---|
| Confirmar con permiso de ubicación | Aprobado | `../issue-35/2026-12-02_issue-35_android_con-permiso.png`, `../issue-35/2026-12-02_issue-35_android_entregada.png` |
| Sin permiso: mensaje y ubicación a mano | Aprobado | `../issue-35/2026-12-02_issue-35_android_sin-permiso.png`, `../issue-35/2026-12-02_issue-35_android_ubicacion-a-mano.png` |
| Sin red: mensaje claro | Aprobado | `../issue-35/2026-12-02_issue-35_android_sin-red.png` |
| Cerrar y abrir sin red conserva la ruta | Aprobado | `../issue-41/2026-12-02_issue-41_android_sin-senal-ruta-guardada.png` |
| En modo avión la confirmación queda en cola | Aprobado | `../issue-41/2026-12-02_issue-41_android_en-cola.png` |
| Al volver la señal se envía | Aprobado | `../issue-41/2026-12-02_issue-41_android_enviada.png` |
| Llega una sola vez (5 entregas de hoy, 5 claves distintas) | Aprobado | `../issue-41/2026-12-02_issue-41_android_una-sola-vez.txt` |

**Defecto encontrado:** la primera APK no conectaba ("No hay conexión con el servidor") aunque Chrome del mismo teléfono abría `/health`: en Android, dart:io solo confía en las CA del sistema e ignora las instaladas por el usuario. Se corrigió en el #129 (la app trae la CA con `ZONALIA_CA` al compilar); las pruebas de esta tabla se hicieron con esa APK. Evidencia en `docs/evidencias/issue-129/`.

La prueba con permiso usó una parada y la de sin permiso, ubicación a mano y sin red usó otra: esa misma confirmación quedó en cola y es la que se envió al volver la señal.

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
