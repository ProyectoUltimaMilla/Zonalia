# Base analítica en MongoDB (#29)

PostgreSQL guarda la operación del día (paquetes, rutas, entregas) con transacciones y reglas. MongoDB, en N4, guarda una copia pensada para **analizar**: documentos ya armados que se leen rápido sin hacer uniones. El análisis y las gráficas (#36) leen de aquí, y así no le pesan a la base de la operación.

## Colecciones

| Colección | Un documento por | Campos principales | Índices |
| --- | --- | --- | --- |
| `eventos` | Cada cambio de estado de un paquete y cada entrega | `tipo` (`cambio_estado` o `entrega`), `zona_id`, `paquete_id`, `estado_anterior`, `estado_nuevo`, `resultado`, `motivo`, `registrado_en` | `(zona_id, paquete_id, registrado_en)`; `(tipo, registrado_en)`; `entrega_id` único para las entregas |
| `ubicaciones` | Cada entrega con coordenadas | `punto` en GeoJSON `[longitud, latitud]`, `repartidor_id`, `registrado_en` | `2dsphere` sobre `punto`; `(repartidor_id, registrado_en)` |
| `incidencias` | Cada entrega fallida | `motivo`, `colonia_id`, `zona_id`, `fecha`, `repartidor_id` | `(zona_id, fecha)`; `motivo` |
| `analisis` | Cada día y zona | `total`, `entregados`, `fallidos`, `tasa_fallo` | `(fecha, zona_id)` único |
| `monitoreo` | Cada nodo cada minuto (#32) | ver `monitoreo-respaldos.md` | `(nodo, medido_en)`; TTL de 7 días |

**Por qué documentos y no tablas:** un evento de entrega ya trae su zona, su repartidor y su ubicación dentro del mismo documento. Para contar fallas por colonia o dibujar dónde se entrega, no hace falta unir cuatro tablas como en PostgreSQL. Los datos personales del destinatario **no** se copian: el ETL usa la cuenta de análisis (#33), que no puede leer `destinatario`.

## El ETL

`python -m zonalia.analisis.etl` (en N4: `docker compose --profile n4 run --rm etl`):

1. **Extrae** de PostgreSQL con la cuenta de análisis, de solo lectura. Prefiere la réplica (N3) para no cargar al primario.
2. **Transforma** cada fila en su documento: el historial en eventos, cada entrega en un evento más su ubicación o su incidencia, y los totales por día y zona.
3. **Carga** en lotes de 5 000 con `insert_many`.

Se puede correr las veces que sea: antes de cargar borra lo que dejó la vez anterior. Los eventos que la API anota en vivo al confirmar una entrega (#27) no se borran ni se repiten (índice único `una_vez_por_entrega`).

## Conteos (29 nov, con los 100 000 paquetes de la semilla 2026)

| Colección | Documentos |
| --- | --- |
| `eventos` | 499 240 |
| `ubicaciones` | 87 860 |
| `incidencias` | 11 950 |
| `analisis` | 715 |

El ETL completo tardó 13 segundos en una laptop. Los 499 240 eventos son los 399 430 cambios de estado del historial más las 99 810 entregas; las 99 810 entregas se reparten en 87 860 entregadas (todas con ubicación) y 11 950 fallidas.

## La consulta de eventos por paquete usa índice

La consulta frecuente es "todo lo que le pasó a un paquete, en orden":

```javascript
db.eventos.find({zona_id: 5, paquete_id: 1}).sort({registrado_en: 1}).explain("executionStats")
```

| | Con el índice `eventos_por_paquete` | Sin índice (recorriendo todo) |
| --- | --- | --- |
| Etapa del plan | `IXSCAN` | `COLLSCAN` |
| Documentos revisados | 5 | 499 240 |
| Tiempo | 0 ms | 114 ms |

Con el índice, MongoDB solo revisa los 5 eventos de ese paquete y ya salen en orden de fecha, así que no tiene que ordenar nada.
