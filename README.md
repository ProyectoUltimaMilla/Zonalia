# Zonalia

Plataforma para organizar la última milla de un centro de distribución local en la ciudad de Aguascalientes: clasifica por zona los paquetes que llegan al día, los asigna a los repartidores y permite supervisar cada entrega. Proyecto Integrador de 7° semestre, Ingeniería en Sistemas Computacionales, UAA (agosto–diciembre 2026).

> El sistema trabaja solo con datos sintéticos. Ningún dato real de la empresa ni de sus clientes entra al repositorio.

## Tecnologías

| Componente | Tecnología |
| --- | --- |
| Aplicación (Android, web y escritorio) | Flutter / Dart |
| Servicios y API REST | Python 3.12, FastAPI, pandas, Matplotlib |
| Base relacional distribuida | PostgreSQL 16 (fragmentación por zona y replicación primario-secundario) |
| Base analítica | MongoDB 7 |
| Infraestructura | Docker Compose, Tailscale (VPN con WireGuard), Nginx (HTTPS), Suricata |
| Integración continua | GitHub Actions: ruff, bandit, pytest, pip-audit, flutter test |

## Arquitectura general

| Nodo | Ubicación | Función |
| --- | --- | --- |
| N1 Servicios | Local | API REST, servidor web e IDS; único punto expuesto por HTTPS |
| N2 Base primaria | Local | PostgreSQL primario con los fragmentos por zona y el directorio de fragmentos |
| N3 Base secundaria | Remoto | Réplica de PostgreSQL; toma el rol de primario si N2 falla |
| N4 Analítica y monitoreo | Remoto | MongoDB y monitoreo de nodos |

Los nodos se comunican por una VPN de Tailscale con IP fijas. Corren en tres laptops: N1 y N4 comparten una, y N2 y N3 van cada uno en la suya, para que la réplica y el vigilante no caigan junto con el primario ([ADR-003](docs/decisiones/ADR-003-nodos.md)). Las tres plataformas de la app hablan solo con la API por HTTPS.

## Estructura del repositorio

```text
servicios/   API, dominio, datos, análisis y generador (Python)
app/         aplicación Flutter
db/          esquema, procedimientos, triggers, replicación y respaldos
infra/       nginx, vpn, firewall, hardening e IDS
docs/        bitácora de IA, decisiones, base de datos, seguridad y evidencias
compose.yaml despliegue de contenedores (un perfil por nodo)
```

## Instalación y ejecución

Estas instrucciones levantan Zonalia completo en **una sola laptop** (perfil `local`): la base, MongoDB, la API, Nginx con HTTPS y la versión web. Se probaron desde una copia limpia del repositorio. El despliegue en los 4 nodos está en [Despliegue en los nodos](#despliegue-en-los-nodos).

### Requisitos

| Programa | Versión | Para qué |
| --- | --- | --- |
| Git | cualquiera reciente | Clonar el repositorio |
| Docker Desktop | 4.x con Docker Compose v2 | Base, MongoDB, API y Nginx |
| Python | 3.12 | Generador de datos y llave de firma |
| Flutter | 3.47.1 | Compilar la app (web, Android y Windows) |

Los comandos van en la terminal de macOS o en PowerShell de Windows, siempre desde la carpeta que se indica. Donde cambian, se dan las dos versiones.

### 1. Clonar y crear el `.env`

```bash
git clone https://github.com/ProyectoUltimaMilla/Zonalia.git
cd Zonalia
python3 infra/crear_env_local.py        # Windows: py infra\crear_env_local.py
```

El script copia `.env.example` a `.env`, genera una contraseña aleatoria para cada cuenta y para las llaves, y pide la contraseña de los usuarios de demostración (10 caracteres o más). `.env` nunca se sube: lo bloquea `.gitignore`.

### 2. Certificados y llave de firma

```bash
docker run --rm -v "${PWD}/infra/tls:/tls" -w /tls postgres:16 sh crear_certificados.sh
```

Crea la CA interna y los certificados de Nginx y PostgreSQL en `infra/tls/certs/` ([infra/tls/README.md](infra/tls/README.md)).

```bash
cd servicios
python3.12 -m venv .venv                 # Windows: py -3.12 -m venv .venv  (o python3 si ya es la 3.12)
source .venv/bin/activate                # Windows: .\.venv\Scripts\Activate.ps1
pip install -e ".[dev]"
python -m zonalia.api.firma ../infra/firma/firma.pem
cd ..
```

La llave Ed25519 firma la foto de cada entrega ([docs/seguridad/firma-entregas.md](docs/seguridad/firma-entregas.md)).

### 3. Levantar los servicios

```bash
docker compose --profile local up -d --build
docker compose --profile local ps
```

`db`, `mongo` y `api` deben decir `healthy`. La primera vez tarda unos minutos porque construye la imagen de la API.

### 4. Datos sintéticos

```bash
cd servicios
python -m zonalia.generador --cargar
cd ..
docker compose exec api python -m zonalia.analisis.etl
```

El generador carga 100 000 paquetes ficticios con semilla fija ([servicios/README.md](servicios/README.md)) y el ETL los copia a MongoDB para los reportes. Para que `rep01` tenga una ruta hoy:

```bash
# macOS
docker compose exec -T db sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"' < db/pruebas/demo_ruta_hoy.sql
```

```powershell
# Windows
Get-Content db\pruebas\demo_ruta_hoy.sql | docker compose exec -T db sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"'
```

### 5. La versión web

```bash
cd app
flutter build web --release --no-web-resources-cdn --base-href /app/ --dart-define=API_URL=https://localhost
cd ..
docker compose --profile local up -d --force-recreate nginx
```

Antes de abrirla, el navegador tiene que confiar en la CA interna (una sola vez; [app/README.md](app/README.md#confiar-en-la-ca-interna)):

- **macOS:** abrir `infra/tls/certs/ca.crt` con Acceso a Llaveros y marcarlo como *Confiar siempre*.
- **Windows:** `certutil -user -addstore Root infra\tls\certs\ca.crt`

Abrir `https://localhost/app/` y entrar con `admin`, `supervisor1` o `rep01` y la contraseña de demostración del paso 1. La documentación de la API queda en `https://localhost/docs`.

### Si algo no sale

| Se ve esto | Qué hacer |
| --- | --- |
| El puerto 443 o el 5432 ya está ocupado | Cambiar `PUERTO_HTTPS` en `.env` (por ejemplo `8443`) y abrir `https://localhost:8443/app/`; en macOS, apagar un PostgreSQL instalado aparte |
| Los reportes salen vacíos | Correr el ETL del paso 4 y después `docker compose restart api` (cada gráfica se guarda 10 minutos) |
| La web no abre o el navegador avisa del certificado | Falta confiar en `ca.crt`, o la web se compiló sin `--no-web-resources-cdn` |
| `api` no llega a `healthy` | `docker compose logs api`: casi siempre es una variable vacía en `.env` o falta `infra/firma/firma.pem` |

### La app en Android y Windows

```bash
cd app
flutter build apk --release --dart-define=API_URL=https://100.64.0.1
flutter build windows --release --dart-define=API_URL=https://100.64.0.1
```

`API_URL` es la IP fija de N1 en Tailscale. El teléfono necesita la app de Tailscale conectada a la red del equipo; la app confía en la CA de Zonalia porque se compila con `ZONALIA_CA` ([infra/tls/README.md](infra/tls/README.md)). Las versiones ya compiladas están en la [versión 1.1.0](https://github.com/ProyectoUltimaMilla/Zonalia/releases/latest).

### Despliegue en los nodos

Cada laptop levanta solo los perfiles de sus nodos con su propio `.env`, unidas por Tailscale: la máquina A `--profile n1 --profile n4`, la B `--profile n2` y la C `--profile n3`.

| Paso | Dónde está |
| --- | --- |
| Qué laptop es cada nodo | [docs/decisiones/ADR-003-nodos.md](docs/decisiones/ADR-003-nodos.md) |
| VPN de Tailscale, IP fijas y política de acceso | [infra/vpn/README.md](infra/vpn/README.md) |
| Firewall, SSH y hardening | [infra/firewall/README.md](infra/firewall/README.md), [infra/ssh/README.md](infra/ssh/README.md), [docs/seguridad/hardening.md](docs/seguridad/hardening.md) |
| Réplica N2 → N3 y prueba de falla | [docs/bd/replicacion.md](docs/bd/replicacion.md), [docs/bd/prueba-falla.md](docs/bd/prueba-falla.md) |
| Respaldos y monitoreo | [docs/bd/monitoreo-respaldos.md](docs/bd/monitoreo-respaldos.md) |

## Pruebas e integración continua

Cada cambio corre en GitHub Actions ([.github/workflows/ci.yml](.github/workflows/ci.yml)): `ruff`, `bandit`, `pytest` con cobertura mínima de 60 % y `pip-audit` en los servicios; `flutter analyze` y las pruebas de widgets en la app. En `main` y en las etiquetas `v*` además compila la APK, la web y la app de Windows.

```bash
cd servicios && pytest            # pruebas de Python
cd app && flutter test            # pruebas de widgets
```

## Documentación

| Tema | Dónde |
| --- | --- |
| Base de datos: requerimientos, modelo, fragmentación, réplica, seguridad | [docs/bd/](docs/bd/) |
| API REST (OpenAPI) | [docs/api/](docs/api/) y `https://localhost/docs` |
| Seguridad: riesgos, marco legal, controles y pruebas | [docs/seguridad/](docs/seguridad/) |
| Análisis de entregas y gráficas | [docs/analisis/](docs/analisis/) |
| Decisiones de diseño (ADR) | [docs/decisiones/](docs/decisiones/) |
| Bitácora de uso de IA | [docs/bitacora-ia.md](docs/bitacora-ia.md) |
| Evidencias de pruebas | [docs/evidencias/](docs/evidencias/) |

## Integrantes y responsabilidades

Cada integrante es responsable principal de un componente, que defiende de forma individual.

| Integrante | Usuario de GitHub | Componente principal |
| --- | --- | --- |
| José Arturo Picazo Zaragoza | @PicazoArturo | Base de datos distribuida e infraestructura; coordinación del proyecto |
| Hugo Vázquez Hernandez | @Huguiti080 | Auditoría y detección de intrusos |
| Juan Jesús Vázquez Martín del Campo | @jesusvazquezmc | API REST, aplicación Flutter y CI |
| Tadeo Andrade Sustaita | @Tadeo123863 | Datos sintéticos y analítica |

## Cómo trabajamos

Todo cambio entra a `main` por pull request revisado por otro integrante. El flujo completo está en [CONTRIBUTING.md](CONTRIBUTING.md). El uso de IA se registra en [docs/bitacora-ia.md](docs/bitacora-ia.md) y las decisiones de diseño en [docs/decisiones/](docs/decisiones/).
