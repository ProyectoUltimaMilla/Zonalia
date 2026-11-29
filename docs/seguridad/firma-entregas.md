# Evidencia de entrega firmada (#27)

Cuando un repartidor confirma una entrega, la API guarda una **evidencia que no se puede cambiar sin que se note**. Esto cubre la parte de criptografía del lineamiento IV-d (integridad y no repudio) y el criterio del #27: "una evidencia alterada se detecta".

## Qué se guarda

| Dato | Dónde | Para qué |
| --- | --- | --- |
| Foto (JPEG o PNG, máximo 5 MB) | Volumen `evidencias` de la API, con nombre `<huella>.jpg` | La prueba visual de la entrega |
| Huella SHA-256 de la foto | `entrega.foto_sha256` | Saber si la foto cambió |
| Firma Ed25519 de la huella | `entrega.firma_ed25519` (base64) | Saber si la huella la puso Zonalia |
| Ubicación (latitud, longitud) | `entrega` y evento en MongoDB | Dónde se confirmó |
| Quién la registró | `entrega.registrada_por` y `paquete_historial.cambiado_por` | Rastro de quién hizo cada cambio |
| Clave de idempotencia (UUID) | `entrega.clave_idempotencia`, con `UNIQUE` | Que la misma confirmación enviada dos veces se guarde una sola vez |

## Cómo se verifica

`GET /entregas/{id}/verificacion` (admin o supervisor) responde:

- `foto_integra`: vuelve a calcular la huella de la foto guardada y la compara con la de la base. Si alguien cambió la foto en el disco, da `false`.
- `firma_valida`: comprueba la firma con la llave pública. Si alguien cambió la huella en la base para que coincida con otra foto, da `false`, porque no tiene la llave privada para firmar la huella nueva.

## Por qué Ed25519

Es firma digital con llave pública: firma rápido, la firma mide 64 bytes y la biblioteca `cryptography` la trae lista. Con un HMAC (llave compartida) cualquiera que tenga la llave para verificar también podría firmar; con Ed25519 se puede dar la llave pública a quien revise sin darle el poder de firmar.

## Reglas que cumple la API

- Solo un **repartidor** confirma, y solo paquetes de **su ruta de hoy** (si no, `403`).
- El paquete debe estar `en_ruta` (el trigger del #11 rechaza otros cambios con `409`).
- `entregado` exige foto; `fallido` exige motivo.
- Se revisan los primeros bytes del archivo: solo pasan JPEG y PNG (`415`), no basta con el nombre.
- Si MongoDB no responde, la entrega se guarda igual en PostgreSQL y la respuesta dice `evento_registrado: false`.

La llave privada vive solo en N1: ver `infra/firma/README.md`.
