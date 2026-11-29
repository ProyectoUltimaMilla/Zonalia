# Seguridad de la base: roles, cifrado en reposo y enmascaramiento (#33)

## Tres cuentas, tres niveles de permiso

| Cuenta | Variable del `.env` | Puede | No puede |
| --- | --- | --- | --- |
| Administrador | `POSTGRES_ADMIN_USER` | Todo: es dueño de las tablas. Se usa solo para crear la base, cargar los 100 mil y dar mantenimiento | — |
| API | `POSTGRES_API_USER` | `SELECT`, `INSERT` y `UPDATE` en las tablas; llamar a `asignar_paquete` | `DELETE`, crear, cambiar o borrar tablas |
| Análisis | `POSTGRES_ANALISIS_USER` | Leer todo para reportes y el ETL (#29, #36) | Leer `destinatario` o los hashes de contraseña; escribir |

Las crea `db/esquema/009_roles.sql` la primera vez que arranca la base; los nombres y las contraseñas salen del `.env`. Así, si alguien roba el token de la API o encuentra una inyección, lo más que puede hacer es lo que hace la API: no puede borrar tablas ni filas (principio de mínimo privilegio, riesgo R04 de `riesgos.md`).

La API no borra filas porque no lo necesita: los usuarios se desactivan (#28) y los paquetes cambian de estado.

## Cifrado en reposo del teléfono y la dirección

- `db/esquema/008_cifrado.sql` activa `pgcrypto` y un trigger que cifra `telefono` y `calle_numero` de `destinatario` al guardar (AES-256 con `pgp_sym_encrypt`). Un `SELECT` directo a la tabla, un respaldo (#39) o la réplica (#19) solo muestran texto que empieza con `-----BEGIN PGP MESSAGE-----`.
- **La llave no está en la base.** Vive en `LLAVE_CIFRADO_DESTINATARIO` del `.env` de N1 (API) y de N2 (carga) y viaja en cada conexión como variable de sesión (`zonalia.llave_cifrado`). Sin ella, `descifrar()` falla con el error `ZN007`.
- La API usa `descifrar(telefono)` solo donde una persona lo necesita: el repartidor, para entregar su paquete (#35).
- Si la llave se pierde, los datos cifrados ya no se recuperan. Por eso se guarda fuera del repo, en el gestor de contraseñas del equipo.

## Enmascaramiento

La vista `destinatario_enmascarado` es lo único que ve la cuenta de análisis:

| Columna | Ejemplo | Cómo se arma |
| --- | --- | --- |
| `seudonimo` | `D-54591746e04c` | Hash SHA-256 del nombre y el paquete: siempre el mismo, pero no se puede regresar al nombre |
| `telefono` | `******3708` | Últimos 4 dígitos, guardados al cifrar (`telefono_mascara`) |
| `colonia_id` | `1234` | La colonia sí se ve: la necesita el análisis de fallas por colonia (#36) |

## Cómo se prueba

Con la base cargada, desde la raíz del repo:

```powershell
docker compose exec -T db sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"' < db/pruebas/033_seguridad.sql
```

Resultado esperado: `OK 1` a `OK 5`. La evidencia está en `docs/evidencias/issue-33/`.
