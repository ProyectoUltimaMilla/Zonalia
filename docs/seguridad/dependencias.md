# Revisión de dependencias

Comprobación de que cada paquete que usa Zonalia existe, viene del repositorio oficial (PyPI o pub.dev) y no tiene vulnerabilidades conocidas (lineamientos IV-f3, issue #48).

## Por qué se revisa

Un asistente de IA puede sugerir un paquete que no existe o con un nombre parecido al real; alguien puede registrar ese nombre con código malicioso (*slopsquatting* o *typosquatting*). Por eso cada paquete se buscó en su repositorio oficial y se comparó su nombre letra por letra con el de su página.

## Cómo se revisó

| Parte | Herramienta | Dónde corre |
| --- | --- | --- |
| Python (`servicios/pyproject.toml`) | `pip-audit` contra la base de vulnerabilidades de PyPI (OSV) | En cada PR, paso *Dependencias vulnerables (pip-audit)* del job `servicios` del CI, y a mano con `pip-audit --skip-editable` |
| Flutter (`app/pubspec.yaml`) | Avisos de seguridad de pub.dev (`https://pub.dev/api/packages/NOMBRE/advisories`, que toma los de GitHub Advisory Database) y la versión que fija `app/pubspec.lock` | A mano |

## Python (servicios)

Resultado de `pip-audit --skip-editable` del 30 nov, repetido el 3 dic con las versiones fijas de la 1.0.0: **No known vulnerabilities found** (el único omitido es `zonalia`, nuestro propio paquete, que no está en PyPI).

| Paquete | Versión revisada | Fuente | Para qué | Resultado |
| --- | --- | --- | --- | --- |
| fastapi | 0.165.0 | PyPI | API REST | Sin vulnerabilidades conocidas |
| uvicorn | 0.55.0 | PyPI | Servidor de la API | Sin vulnerabilidades conocidas |
| argon2-cffi | 25.1.0 | PyPI | Hash de contraseñas | Sin vulnerabilidades conocidas |
| pyjwt | 2.15.1 | PyPI | Tokens de sesión | Sin vulnerabilidades conocidas |
| psycopg (binary) | 3.3.9 | PyPI | Conexión a PostgreSQL | Sin vulnerabilidades conocidas |
| pandas | 3.1.2 | PyPI | Limpieza de manifiestos y análisis | Sin vulnerabilidades conocidas |
| tzdata | 2026.6 | PyPI | Zona horaria de Aguascalientes | Sin vulnerabilidades conocidas |
| cryptography | 51.0.0 | PyPI | Firma Ed25519 de las entregas | Sin vulnerabilidades conocidas |
| python-multipart | 0.0.34 | PyPI | Subir fotos y manifiestos | Sin vulnerabilidades conocidas |
| pymongo | 4.20.2 | PyPI | Conexión a MongoDB | Sin vulnerabilidades conocidas |
| matplotlib | 3.11.2 | PyPI | Gráficas de los reportes | Sin vulnerabilidades conocidas |
| pytest, pytest-cov, httpx | 9.2.0, 7.1.0, 0.29.0 | PyPI | Pruebas (solo desarrollo) | Sin vulnerabilidades conocidas |
| ruff, bandit, pip-audit | 0.17.6, 1.9.4, 2.10.1 | PyPI | Estilo y seguridad del código (solo desarrollo) | Sin vulnerabilidades conocidas |
| faker, python-dotenv | 40.69.0, 1.2.4 | PyPI | Datos sintéticos y `.env` (solo desarrollo) | Sin vulnerabilidades conocidas |

Hasta la 1.0.0, `pyproject.toml` no fijaba versiones y cada instalación tomaba la más nueva. Desde la 1.0.0 (#52) cada paquete va con `==` y la versión de esta tabla: la imagen de la API y el CI instalan siempre lo mismo que se probó, y el generador da los mismos datos con la misma semilla. La contraparte es que una corrección de seguridad ya no llega sola: para actualizar se cambia el número en `pyproject.toml` y el CI vuelve a correr las pruebas y `pip-audit`.

## Flutter (app)

Versiones de `app/pubspec.lock` del 30 nov. Todas vienen de pub.dev (`source: hosted`) y de un publicador verificado.

| Paquete | Versión | Publicador verificado en pub.dev | Para qué | Avisos de seguridad |
| --- | --- | --- | --- | --- |
| provider | 6.1.5+1 | dash-overflow.net | Estado de la app | Ninguno |
| http | 1.6.0 | dart.dev | Llamadas a la API | Uno (GHSA-4rgh-jx4f-qfcq, inyección de encabezados) que solo afecta versiones anteriores a 0.13.3: **no aplica** |
| image_picker | 1.2.4 | flutter.dev | Foto de la entrega | Ninguno |
| geolocator | 14.1.2 | baseflow.com | Ubicación de la entrega | Ninguno |
| sqflite, sqflite_common_ffi | 2.4.6, 2.4.7 | tekartik.com | Guardar la ruta y la cola sin señal (Android y Windows) | Ninguno |
| shared_preferences | 2.5.6 | flutter.dev | Guardar la ruta y la cola en la web | Ninguno |
| path | 1.9.1 | dart.dev | Ruta del archivo de la base local | Ninguno |
| file_picker | 13.4.1 | victorcarreras.dev | Elegir el manifiesto (#42) | Ninguno |
| cupertino_icons | 1.0.9 | flutter.dev | Íconos | Ninguno |
| flutter_map | 8.4.0 | fleaflet.dev | Mapa de entregas (#54) con mosaicos de OpenStreetMap | Ninguno |
| latlong2 | 0.10.1 | femtopedia.de | Coordenadas para el mapa; lo pide flutter_map | Ninguno |
| flutter_secure_storage | 11.2.0 | steenbakker.dev | Guardar el token y el rol cifrados (Keystore en Android, DPAPI en Windows, WebCrypto en la web), riesgo R02 | Ninguno (revisado el 5 dic) |
| flutter_lints | 6.0.0 | flutter.dev | Reglas de `flutter analyze` (solo desarrollo) | Ninguno |

## Actualizaciones automáticas y actions fijadas (5 dic)

- **Dependabot** (`.github/dependabot.yml`) revisa cada lunes las actions del CI, los paquetes de Python y los de Flutter, y abre un PR por actualización. Esto resuelve la contraparte de fijar versiones: una corrección de seguridad ya no se queda sin llegar, porque el PR aparece solo y pasa por el CI y por la revisión de otra persona.
- **Actions fijadas por SHA** (`.github/workflows/ci.yml`): cada `uses:` apunta al SHA completo del commit de la action, con la versión en un comentario (por ejemplo `actions/checkout@11d5960… # v4.4.0`). Una etiqueta como `v4` la puede mover el dueño de la action (o alguien que robe su cuenta) a otro código; un SHA no cambia. Dependabot actualiza el SHA y el comentario juntos.
- **Permisos mínimos del CI**: `permissions: contents: read`. Ningún paso del CI necesita escribir en el repositorio.

## Imágenes de Docker

No son parte de este issue (paquetes de Python y Flutter), pero se anotan: `postgres:16`, `mongo:7`, `nginx:1.27-alpine` y `python:3.12-slim` son imágenes oficiales de Docker Hub, y `jasonish/suricata:7.0` es la que recomienda el proyecto Suricata. `compose.yaml` las fija por versión mayor.

## Cómo repetir la revisión

```bash
cd servicios
pip-audit --skip-editable

cd ../app
flutter pub outdated
```

Para cada paquete de Flutter, abrir `https://pub.dev/packages/NOMBRE` y revisar el publicador y la pestaña *Versions*; los avisos están en `https://pub.dev/api/packages/NOMBRE/advisories`.
