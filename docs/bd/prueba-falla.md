# Prueba de pérdida de nodo y de partición de red (#25)

## Cómo funciona

- **El vigilante** (`servicios/src/zonalia/vigilante/`) corre en N1 como servicio de compose (`vigilante`, perfil `n1`). Cada 5 segundos se conecta a N2 y a N3 con su propia cuenta (`010_vigilante.sql`), por TLS:
  - a N2 le pregunta si responde y si acepta escrituras;
  - a N3 le pregunta si sigue recibiendo de N2 (`pg_stat_wal_receiver`) y si ya es primario.
- **La regla** (`decision.py`, ADR-004) solo promueve N3 cuando N1 **y** N3 dejan de ver a N2 en 3 revisiones seguidas. Las pruebas de `tests/test_vigilante.py` cubren cada escenario.
- **La API no se reconfigura**: `POSTGRES_HOSTS=100.64.0.2,100.64.0.3` con `target_session_attrs=read-write` hace que libpq use el nodo que acepta escrituras.
- **Si N2 regresa** como primario después de la promoción, el vigilante le pone `default_transaction_read_only = on`: la API ya no lo elige y no hay dos primarios.
- **El directorio de fragmentos** (#12) pasa a decir que las 5 zonas viven en N3.

## Escenarios

| Escenario | Qué ve el vigilante | Qué hace | Qué pasa con la API |
| --- | --- | --- | --- |
| Todo bien | N1 ve a N2; N3 recibe de N2 | Nada | Escribe en N2 |
| N2 se apaga | N1 no ve a N2; N3 no recibe | Espera 3 revisiones y promueve N3 | Unos segundos sin escribir; después escribe en N3 |
| Se corta N2-N3 | N1 ve a N2; N3 no recibe | Nada (evita dos primarios) | Las escrituras esperan hasta que N3 vuelva (réplica síncrona, ADR-002) |
| Se corta N1-N2 | N1 no ve a N2; N3 sí recibe | Nada: N2 está vivo | Sin base hasta que vuelva la conexión |
| N2 regresa tras la promoción | N2 acepta escrituras y N3 es primario | Pone N2 en solo lectura | Sigue en N3 |

## Prueba con dos bases (1 dic)

Se hace el martes 1 dic entre laptops por la VPN. Los resultados y el video quedan en `docs/evidencias/issue-25/`.

## Reincorporar N2 como réplica de N3

N2 ya no es primario: se vuelve a copiar desde N3 (así queda idéntico y sincronizado). Con 100 mil paquetes tarda segundos.

1. En N3, el slot para N2:

   ```sql
   SELECT pg_create_physical_replication_slot('replica_n2');
   ```

2. En N2 (PowerShell o terminal, desde la raíz del repo), con `PRIMARIO_HOST=100.64.0.3` en el `.env`:

   ```powershell
   docker compose --profile n2 down -v
   docker compose --profile n2 run --rm --no-deps --user postgres --entrypoint bash db -c 'PGPASSWORD="$POSTGRES_REPLICACION_PASSWORD" pg_basebackup -h 100.64.0.3 -U "$POSTGRES_REPLICACION_USER" -D /var/lib/postgresql/data -R -S replica_n2 -X stream -P'
   docker compose --profile n2 up -d db
   ```

3. En N3, `db/replicacion/estado.sql` debe mostrar a N2 en `streaming`. Para volver a la réplica síncrona: `ALTER SYSTEM SET synchronous_standby_names = '*'` y `SELECT pg_reload_conf()` en N3.

## Salida de emergencia de la réplica síncrona

Si N3 se cae o se corta la red, N2 no confirma **ninguna** escritura, ni siquiera las de un administrador (así lo decidió el ADR-002). Si hace falta escribir de todos modos (por ejemplo, para la demostración), en N2:

```sql
ALTER SYSTEM SET synchronous_standby_names = '';
SELECT pg_reload_conf();
```

`ALTER SYSTEM` no espera a la réplica, así que siempre funciona. Las escrituras que estaban esperando se confirman en ese momento.
