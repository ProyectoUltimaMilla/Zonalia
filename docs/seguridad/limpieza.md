# Limpieza de datos personales

Cómo cumple Zonalia los plazos de conservación que fija el marco legal (`marco-legal.md`, LFPDPPP): los datos del destinatario y la foto de la entrega se guardan hasta 30 días después de la entrega y la bitácora de accesos 12 meses. Issue #104 (la foto, en su propio issue).

## Qué se limpia y cuándo

| Dato | Plazo | Qué pasa al vencer | Dónde |
| --- | --- | --- | --- |
| Nombre, teléfono, dirección y referencias del destinatario | 30 días después de la última visita del paquete (entregado o devuelto) | Se reemplazan por `Anonimizado` o se vacían. Se marca `anonimizado_en` | `destinatario` (N2), función `anonimizar_destinatarios()` en `db/esquema/013_limpieza.sql` |
| Coordenadas de la entrega | Igual que el destinatario | Se redondean a 2 decimales (unos 1.1 km, del tamaño de una colonia) | `entrega` (N2), misma función |
| Foto de la entrega (#27) | 30 días después de la entrega | Se borra el archivo y se vacía `foto_ruta`. Se quedan la huella SHA-256 y la firma Ed25519 | Volumen `evidencias` (N1) y `entrega` (N2), `borrar_fotos_vencidas()` en `servicios/src/zonalia/limpieza/tareas.py` |
| Bitácora de accesos de la API (#16) | 12 meses | Se quitan las líneas más viejas | Archivo `BITACORA_ACCESOS_RUTA` en el volumen `bitacora` (N1) |

Se quedan la colonia y la zona del paquete, su historial y la entrega (resultado, hora, huella y firma de la foto), que es lo que usan los reportes (#36).

**Por qué se borra la foto y no la huella.** La foto puede mostrar al destinatario, a quien recibió o la fachada de su casa, así que también es un dato personal. Pasados los 30 días ya no hace falta la imagen, pero sí poder probar que la entrega se registró con una foto y que nadie cambió el registro: para eso basta la huella y su firma. Después de la limpieza, `GET /entregas/{id}/verificacion` responde `tiene_foto: false` y sigue comprobando `firma_valida`. Si dos entregas comparten la misma foto (el archivo se llama como su huella), no se borra mientras la más nueva tenga menos de 30 días. Los paquetes que siguen en reparto o que fallaron y esperan otra visita no se tocan.

MongoDB (N4) recibe las coordenadas por el ETL (#29), que vuelve a copiar todo desde PostgreSQL cada vez que corre: en la siguiente corrida ya llegan redondeadas.

## Cómo corre

El servicio `limpieza` de `compose.yaml` (perfil `n1`, también en `local`) corre `python -m zonalia.limpieza` una vez al día (`LIMPIEZA_HORAS`). Usa la cuenta de la API, que ya puede actualizar esas tablas, y no necesita la llave de cifrado: un destinatario anonimizado ya no tiene nada que cifrar, por eso `013_limpieza.sql` hace que el trigger de cifrado (#33) se lo salte.

Se puede correr las veces que sea: lo que ya está anonimizado no se vuelve a tocar. Si la base no responde, lo deja en la bitácora y lo intenta en la siguiente vuelta.

La API escribe la bitácora con `WatchedFileHandler`: cuando la limpieza reemplaza el archivo recortado, la API lo vuelve a abrir y sigue escribiendo en el nuevo. Una línea que no se puede leer se conserva; la limpieza nunca borra lo que no entiende.

## Comandos

```bash
# Una base que ya existía no corre 013 sola (PostgreSQL solo corre db/esquema la primera vez).
docker compose exec -T db sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -f /docker-entrypoint-initdb.d/013_limpieza.sql'

# Una sola limpieza, para probar
docker compose --profile local run --rm limpieza python -m zonalia.limpieza --una-vez

# Revisar: cuántos destinatarios están anonimizados
docker compose exec -T db sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT count(*) FROM destinatario WHERE anonimizado_en IS NOT NULL"'
```

Los datos sintéticos (#15) tienen entregas de junio a octubre de 2026, así que la primera limpieza anonimiza casi todos los destinatarios. Es lo esperado: la ruta de demostración (`db/pruebas/demo_ruta_hoy.sql`) usa paquetes de hoy, que no se tocan.

## Resultado de la prueba (30 nov, base local con los 100 000 paquetes)

| Prueba | Resultado |
| --- | --- |
| Primera corrida | 87 860 destinatarios anonimizados en 2.2 s |
| Segunda corrida | 0 (no repite) |
| Anonimizados con teléfono, referencias o nombre | 0 |
| Coordenadas con más de 2 decimales en los anonimizados | 0 |
| `anonimizar_destinatarios(0)` | Error ZN010 (los días deben ser 1 o más) |

Las pruebas automáticas están en `servicios/tests/test_limpieza.py`; la que usa la base real corre dentro de una transacción que se deshace y solo con `ZONALIA_PRUEBA_BD=1`.
