# Documentación de la API (#45)

La API de Zonalia se documenta sola con **OpenAPI**: FastAPI arma la documentación a partir del código, así nunca se queda atrás de lo que la API hace de verdad.

| Dónde | Qué es |
| --- | --- |
| `https://100.64.0.1/docs` (o `https://localhost/docs` en tu laptop) | Swagger: cada ruta con su descripción, sus parámetros, un ejemplo y los errores que responde. Se puede probar con el botón **Try it out** |
| `docs/api/openapi.json` | El mismo documento exportado a un archivo, para revisarlo sin levantar la API |

## De dónde sale cada parte

| Parte | Dónde vive en el código |
| --- | --- |
| Descripción general, cómo autenticarse y grupos | `servicios/src/zonalia/api/documentacion.py` |
| Descripción de cada ruta | El docstring de su función (por ejemplo, `def login` en `auth.py`) |
| Cuerpo y su ejemplo | Los modelos de pydantic (`DatosLogin`, `NuevaAsignacion`, `NuevoUsuario`, `CambiosUsuario`) |
| Errores con su ejemplo | `responses=errores(401, 403, ...)` en cada `@router` |

Las pruebas de `servicios/tests/test_openapi.py` fallan si alguien agrega una ruta sin descripción, sin grupo, sin el `401` (si pide token) o sin ejemplo en sus errores.

## Rutas

| Método | Ruta | Grupo | Qué hace | Errores |
| --- | --- | --- | --- | --- |
| POST | `/auth/login` | autenticación | Devuelve un JWT si el usuario existe, está activo y la contraseña coincide | 401, 422, 429 |
| GET | `/auth/yo` | autenticación | Datos del usuario del token | 401 |
| GET | `/zonas` | paquetes | Zonas con cuántos paquetes tiene cada una por asignar | 401 |
| GET | `/resumen-del-dia` | paquetes | Entregas por zona del día, para el panel | 401, 403, 422 |
| GET | `/paquetes` | paquetes | Paquetes filtrados por zona y estado | 401, 403, 422 |
| POST | `/asignaciones` | paquetes | Asigna un paquete a un repartidor de su zona | 401, 403, 404, 409, 422 |
| GET | `/usuarios` | usuarios | Todos los usuarios | 401, 403 |
| POST | `/usuarios` | usuarios | Alta de un usuario | 401, 403, 404, 409, 422 |
| PATCH | `/usuarios/{usuario_id}` | usuarios | Cambios o baja (`activo=false`) | 401, 403, 404, 409, 422 |
| GET | `/repartidores` | usuarios | Repartidores con su carga del día | 401, 403, 422 |
| GET | `/mi-ruta` | entregas | La ruta de hoy del repartidor | 401, 403 |
| POST | `/mi-ruta/iniciar` | entregas | Los paquetes pasan a "en ruta" | 401, 403 |
| POST | `/entregas` | entregas | Confirma una entrega con foto, ubicación y firma | 401, 403, 409, 413, 415, 422 |
| GET | `/entregas/{entrega_id}/verificacion` | entregas | Comprueba la huella y la firma de la foto | 401, 403, 404, 422 |
| GET | `/mapa/entregas` | mapa | Dónde se entregó cada paquete de un día (solo guía, zona, resultado y coordenadas; el repartidor solo ve las suyas) | 401, 403, 422 |
| GET | `/demo/nodos` | demostración | Escenarios de la demostración de fallas y estado de cada contenedor. Solo admin; 404 si `DEMO_FALLAS` no está activado (#140) | 401, 403, 404 |
| POST | `/demo/nodos/{nodo}/{accion}` | demostración | Pausa N3, detiene o levanta N4, o detiene N2 por medio del agente de su máquina; queda en la bitácora (#140) | 401, 403, 404, 409, 422, 502 |
| GET | `/monitoreo` | monitoreo | Estado de los 4 nodos | 401, 403, 503 |
| POST | `/manifiestos` | manifiestos | Importa un manifiesto CSV o JSON | 401, 403, 409, 413, 415, 422 |
| GET | `/reportes/{indicador}` | reportes | Una de las 4 gráficas, en PNG | 401, 403, 422, 503 |
| GET | `/health` | salud | Prueba de vida | — |

El `429` de FastAPI en `POST /auth/login` incluye `Retry-After` en segundos. Cuando
el bloqueo se debe únicamente a intentos en curso, indica un segundo para volver a
consultar. Nginx aplica su propio límite a los `POST` por IP y su respuesta `429` se
emite sin `Retry-After`. Las peticiones `OPTIONS` de CORS no consumen ese cupo.

## Cómo se actualiza el archivo

Cada vez que cambia una ruta, desde `servicios`:

```powershell
python -m zonalia.api.exportar_openapi ../docs/api/openapi.json
```

Necesita `JWT_SECRETO` en el entorno, porque la API no arranca sin él, pero su valor no cambia el documento: basta uno de prueba de 32 caracteres o más. No necesita la base ni MongoDB.

```powershell
$env:JWT_SECRETO = "solo-para-exportar-la-documentacion"
```

En macOS: `export JWT_SECRETO=solo-para-exportar-la-documentacion`.
