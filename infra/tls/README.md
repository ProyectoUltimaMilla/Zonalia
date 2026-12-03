# HTTPS y TLS de Zonalia (#26)

Todo lo que viaja entre nodos o hacia la app va cifrado con TLS: la app y la web hablan con Nginx (N1) por HTTPS, y la API habla con PostgreSQL (N2 o N3) por TLS. Los certificados los firma una **CA interna** del equipo.

## Por qué una CA interna

Zonalia corre en laptops dentro de una VPN de Tailscale, sin dominio público, así que una CA pública (como Let's Encrypt) no puede emitir certificados para `100.64.0.1`. Con una CA propia:

- Cada nodo tiene su certificado con sus nombres y su IP fija de Tailscale (`infra/vpn/README.md`).
- Los clientes (API, navegador, app) confían solo en `ca.crt` y así detectan a un impostor (ataque de intermediario).
- La llave de la CA (`ca.key`) la guarda solo Arturo; nunca se copia a los nodos ni al repo.

## Archivos

Los crea `crear_certificados.sh` en `infra/tls/certs/`, que **nunca se sube** (`.gitignore`):

| Archivo | Dónde se usa | Para qué |
| --- | --- | --- |
| `ca.crt` | N1 (API) y cada dispositivo que abre la web | Verificar los certificados de Nginx y de PostgreSQL |
| `ca.key` | Solo la laptop de Arturo | Firmar certificados nuevos |
| `nginx.crt` y `nginx.key` | N1 | HTTPS de Nginx (`zonalia.local`, `100.64.0.1`, `localhost` y `nginx`, el nombre con el que el monitoreo de N4 le pregunta dentro de Docker) |
| `postgres.crt` y `postgres.key` | N2 y N3 | TLS de PostgreSQL (`db`, `db-replica`, `100.64.0.2`, `100.64.0.3`, `localhost`) |

## Cómo se crean

Desde la raíz del repo, en PowerShell o en la terminal de macOS (usa el `openssl` de la imagen de PostgreSQL, así sale igual en todas las laptops):

```powershell
docker run --rm -v "${PWD}/infra/tls:/tls" -w /tls postgres:16 sh crear_certificados.sh
```

Para trabajar en tu laptop cada quien crea los suyos. Para el despliegue (#44), Arturo crea la CA una vez y pasa a cada nodo solo los archivos de la tabla, por la VPN o en USB, nunca por chat ni por el repo. Si cambian las IP de Tailscale, se cambian en `crear_certificados.sh` y se vuelve a correr: la CA se reutiliza, así que la app ya compilada sigue confiando.

## Qué se configuró

- **Nginx (N1)**: `infra/nginx/zonalia.conf.template`. El puerto 80 solo responde `301` hacia HTTPS. El 443 usa TLS 1.2 o 1.3, manda `Strict-Transport-Security` (el navegador ya no intenta HTTP) y no dice su versión.
- **PostgreSQL (N2 y N3)**: `db/replicacion/tls.sh` arranca la base con `ssl=on`, TLS 1.2 como mínimo y `log_connections=on`. `pg_hba.conf` usa `hostssl`: una conexión por red sin cifrar se rechaza.
- **API (N1)**: se conecta con `sslmode=verify-full` y la CA (`POSTGRES_SSLMODE` y `POSTGRES_SSLROOTCERT`): cifra y además comprueba que del otro lado está de verdad la base de Zonalia.

## Cómo se prueba

```powershell
curl.exe -I http://localhost/health                                   # 301 hacia https
curl.exe --cacert infra/tls/certs/ca.crt https://localhost/health      # {"estado":"ok"}
curl.exe https://localhost/health                                     # error: certificado no confiable
docker compose exec api python -c "import psycopg; from zonalia.datos.usuarios import conninfo_desde_entorno as c; print(psycopg.connect(c()).execute('SELECT current_user, ssl, version FROM pg_stat_ssl WHERE pid = pg_backend_pid()').fetchone())"
```

La última línea debe mostrar `('zonalia_api', True, 'TLSv1.3')`. La evidencia está en `docs/evidencias/issue-26/`.

## Limitaciones conocidas

- El navegador o el teléfono deben tener instalada `ca.crt` como certificado de confianza para abrir la web sin advertencia.
- La app de Flutter en Android **no** usa las CA que el usuario instala en Ajustes: dart:io solo confía en las del sistema y no lee `network_security_config.xml`. Por eso la app trae la CA dentro, al compilar (sección siguiente).
- Suricata (#24) ya no puede leer el contenido del tráfico que llega al 443, porque va cifrado. Eso es lo esperado: lo analiza el #31.

## La CA dentro de la app (Android y Windows)

La app lee el certificado de la CA de la variable `ZONALIA_CA` al compilar (base64 de `ca.crt`) y confía en él además de en las CA del sistema (`app/lib/core/api/cliente_http_io.dart`). Se sigue validando el certificado completo: firma de la CA y nombre del servidor. `ca.crt` es público; `ca.key` nunca sale de `infra/tls/certs/` y nunca se sube.

```powershell
# Windows (PowerShell), desde app/
$ca = [Convert]::ToBase64String([IO.File]::ReadAllBytes("..\infra\tls\certs\ca.crt"))
flutter build apk --release --dart-define=API_URL=https://100.64.0.1 --dart-define=ZONALIA_CA=$ca
```

```bash
# macOS, desde app/
flutter build apk --release --dart-define=API_URL=https://100.64.0.1 --dart-define=ZONALIA_CA=$(base64 -i ../infra/tls/certs/ca.crt | tr -d '\n')
```

En GitHub Actions el valor sale de la variable del repositorio `ZONALIA_CA` (Settings > Secrets and variables > Actions > Variables). Si la CA de los nodos cambia, se actualiza la variable y se vuelve a compilar.
