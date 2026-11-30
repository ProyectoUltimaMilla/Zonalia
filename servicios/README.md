# servicios

Servicios en Python 3.12 (lineamientos IV-b y IV-e1): API REST (FastAPI), dominio en POO, acceso a datos, limpieza con pandas, análisis y gráficas, y generador de datos sintéticos. Responsable principal: Jesús (API) y Tadeo (datos y análisis).

- Se crea en el issue #7 (esqueleto) y la CI en el #8.
- Las pruebas van en `servicios/tests/` (cobertura mínima de 60 %, IV-f2).
- Los datos que genera el generador van en `servicios/salida/`, que no se sube (se regeneran con semilla fija).

## Cómo crear el entorno

Desde la carpeta `servicios`, con Python 3.12:

```powershell
py -3.12 -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
pip install -e ".[dev]"
```

En macOS o Linux: `python3.12 -m venv .venv` y `source .venv/bin/activate`.

## Variables de entorno

La API lee su configuración del `.env` de la raíz del repo (copia de `.env.example`, nunca se sube). Para correrla en tu laptop necesitas al menos:

- `JWT_SECRETO`: texto aleatorio de 32 caracteres o más. Genéralo con `python -c "import secrets; print(secrets.token_urlsafe(48))"`.
- `CORS_ORIGENES`: los orígenes web que pueden llamar a la API, separados por comas (en desarrollo, `http://localhost:5173`).

Las pruebas no necesitan `.env`: `tests/conftest.py` pone valores de prueba.

## Cómo probar

```powershell
ruff check .
ruff format --check .
pytest
uvicorn zonalia.api.main:app --reload --env-file ../.env
```

La API queda en http://127.0.0.1:8000/health y la documentación en http://127.0.0.1:8000/docs.

El inicio de sesión (`POST /auth/login`) y `GET /auth/yo` aparecen en `/docs`. Para probarlos con la base, levanta `db` con el compose y da de alta un usuario con el hash que genera `python -m zonalia.api.seguridad` (pide la contraseña sin mostrarla).

## Ruta y entregas del repartidor (#27)

| Endpoint | Quién | Qué hace |
| --- | --- | --- |
| `GET /mi-ruta` | repartidor | Sus paradas de hoy, con teléfono y dirección descifrados |
| `POST /mi-ruta/iniciar` | repartidor | Pasa sus paquetes `asignado` a `en_ruta` |
| `POST /entregas` | repartidor | Confirma una entrega (formulario con foto, ubicación y clave de idempotencia) |
| `GET /entregas/{id}/verificacion` | admin, supervisor | Dice si la foto sigue íntegra y si la firma es válida |

Los paquetes del generador tienen fechas pasadas, así que nadie tiene ruta hoy. Para probar, asígnale 12 paquetes de hoy a `rep01`:

```bash
docker compose exec -T db sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"' < db/pruebas/demo_ruta_hoy.sql
```

Cómo se protege la evidencia: `docs/seguridad/firma-entregas.md`.

## Importar manifiestos (#30)

`POST /manifiestos` (supervisor o admin) recibe el manifiesto del día como archivo `.csv` o `.json` (máximo 2 MB) y la `paqueteria_id` (1 = J&T Express). Usa los importadores del #22 con el catálogo de colonias de la base, guarda en una sola transacción el manifiesto, los paquetes en la partición de su zona y los destinatarios (el trigger del #33 cifra teléfono y dirección), y responde:

```json
{"manifiesto_id": 145, "guardados": 4, "duplicados_en_archivo": 1, "rechazados": [{"guia": "JT9900000005", "motivo": "Código postal inválido: '2000'"}]}
```

| Código | Cuándo |
| --- | --- |
| `201` | Se guardó al menos un paquete |
| `409` | Ese archivo ya se importó para esa paquetería, o todas sus guías ya estaban registradas |
| `413` / `415` | Archivo de más de 2 MB o que no es `.csv` ni `.json` |
| `422` | Faltan columnas, el JSON no es una lista o ninguna fila es válida (con la lista de rechazados) |

Para probarlo con el manifiesto de ejemplo, primero guarda el token del supervisor en `$env:TOKEN` (sale de `POST /auth/login`):

```powershell
curl.exe --cacert ..\infra\tls\certs\ca.crt -H "Authorization: Bearer $env:TOKEN" -F archivo=@tests/datos/manifiesto_sucio.csv https://localhost/manifiestos
```

## Análisis y reportes (#29, #36)

- `python -m zonalia.analisis.etl` copia de PostgreSQL a MongoDB los eventos, ubicaciones, incidencias y totales por día y zona (`docs/bd/mongodb.md`).
- `python -m zonalia.analisis.reportes ../docs/analisis` dibuja las 4 gráficas (`docs/analisis/README.md`). La API las da en `GET /reportes/{indicador}`.

## Generador de datos sintéticos (#15)

Crea 100 000 paquetes ficticios con semilla fija (la misma semilla da siempre los mismos datos): destinatarios inventados con Faker, un manifiesto por día en CSV y JSON, rutas, asignaciones, entregas y el historial de estados. Las colonias y zonas son las del catálogo de `db/catalogos/` (#9). Ningún dato es real.

```text
python -m zonalia.generador                       # solo genera los archivos en servicios/salida/
python -m zonalia.generador --cargar              # además los carga a la base (debe estar vacía)
python -m zonalia.generador --cargar --reiniciar  # vacía las tablas y vuelve a cargar
```

Para cargar, la base del compose debe estar arriba (`docker compose --profile local up -d db`, desde la raíz). Se conecta con `POSTGRES_ADMIN_USER` y `POSTGRES_ADMIN_PASSWORD` del `.env`.

`CONTRASENA_DEMO` del `.env` es la contraseña de los usuarios de demostración (`admin`, `supervisor1` a `supervisor3`, `rep01` en adelante). Si está vacía, nadie puede entrar con ellos.

En `servicios/salida/` quedan `manifiestos/jt_AAAA-MM-DD.csv` y `.json`, y `conteo_por_zona.csv`, que usa el ADR-001 (#12). La carpeta no se sube.
