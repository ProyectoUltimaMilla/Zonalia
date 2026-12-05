# Reporte técnico del proyecto Zonalia

**Plataforma de última milla para un centro de distribución en Aguascalientes**

| | |
| --- | --- |
| Institución | Universidad Autónoma de Aguascalientes, Ingeniería en Sistemas Computacionales, 7° semestre |
| Periodo | Agosto a diciembre de 2026 |
| Materias | Ingeniería de Datos I · Programación Python · Programación de Dispositivos Móviles · Seguridad en Sistemas de Cómputo I |
| Equipo | José Arturo Picazo Zaragoza (coordinación, base distribuida e infraestructura) · Juan Jesús Vázquez Martín del Campo (API, app Flutter y CI) · Hugo Vázquez Hernandez (auditoría y detección de intrusos) · Tadeo Andrade Sustaita (datos sintéticos y analítica) |
| Repositorio | https://github.com/ProyectoUltimaMilla/Zonalia (versión 1.1.0) |

Este documento es el producto IX b de los *Lineamientos del Proyecto Integrador*: un apartado por materia (presentación, introducción, contenido, conclusiones y bibliografía) y un apartado de uso de IA. Cada afirmación remite al archivo del repositorio que la respalda, para que se pueda comprobar.

## Índice

1. [El proyecto en una página](#el-proyecto-en-una-página)
2. [Ingeniería de Datos I](#1-ingeniería-de-datos-i)
3. [Programación Python](#2-programación-python)
4. [Programación de Dispositivos Móviles](#3-programación-de-dispositivos-móviles)
5. [Seguridad en Sistemas de Cómputo I](#4-seguridad-en-sistemas-de-cómputo-i)
6. [Uso de inteligencia artificial](#5-uso-de-inteligencia-artificial)
7. [Conclusiones generales](#conclusiones-generales)

---

## El proyecto en una página

**Problema.** Un centro de distribución familiar de Aguascalientes reparte para J&T los paquetes de tiendas en línea (Shein, TikTok Shop) que llegan cada mañana, unos 700 al día según la estimación de J&T para ese centro. Hoy la clasificación por zona, la asignación a cada repartidor y el seguimiento se hacen a mano: no se sabe en tiempo real qué se entregó, qué falló ni por qué, y no queda evidencia confiable de cada entrega.

**Solución.** Zonalia clasifica cada paquete en una de 5 zonas de la ciudad (Centro, Norte, Oriente, Sur y Poniente) según el código postal de su colonia, permite al supervisor asignarlos a los repartidores y al repartidor confirmar cada entrega con foto, ubicación y firma digital, aunque se quede sin señal. El administrador ve el avance del día, los reportes y el estado de los nodos.

**Arquitectura.** 4 nodos en contenedores, unidos por una VPN de Tailscale con IP fijas ([ADR-003](../decisiones/ADR-003-nodos.md)):

| Nodo | Qué corre | Máquina |
| --- | --- | --- |
| N1 Servicios | API REST (FastAPI), Nginx con HTTPS, web, vigilante, Suricata | A (Windows) |
| N2 Base primaria | PostgreSQL 16 con los 5 fragmentos por zona | B (macOS) |
| N3 Base réplica | PostgreSQL 16, réplica síncrona; se promueve si N2 cae | C (Windows) |
| N4 Analítica | MongoDB 7, ETL y monitoreo | A (Windows) |

La app Flutter funciona en Android (repartidor), web y Windows (supervisor y administrador), y solo habla con la API por HTTPS. Se trabaja con 100 000 paquetes sintéticos; ningún dato real entra al repositorio.

**Alcance y escala.** Una sola ciudad y un solo centro. La fragmentación por zona permite que el mismo esquema crezca agregando particiones o moviendo zonas a otros nodos (`directorio_fragmentos`), sin cambiar la app.

---

## 1. Ingeniería de Datos I

### 1.1 Presentación

Apartado de la base de datos distribuida de Zonalia: requerimientos, modelo relacional, lógica en la base, arquitectura distribuida y postura CAP, fragmentación, replicación con prueba de falla, monitoreo y respaldos, seguridad de la base y la base analítica en MongoDB. Responsable principal: José Arturo Picazo Zaragoza; generador de datos y analítica: Tadeo Andrade Sustaita.

### 1.2 Introducción

La operación del centro depende de una sola pregunta repetida cientos de veces al día: *¿qué paquetes de esta zona faltan y quién los lleva?* Por eso la zona es el eje de todo el diseño: es la forma en que se trabaja (una cuadrilla por zona), la forma en que se consulta y la forma en que se fragmenta. El objetivo de la materia en el proyecto es que la base sea correcta (llaves, reglas y transacciones), que esté distribuida con una postura CAP decidida y defendida con datos, y que sobreviva a la pérdida de un nodo sin perder información.

### 1.3 Contenido

**Requerimientos** ([docs/bd/requerimientos.md](../bd/requerimientos.md)). Tres roles (administrador, supervisor y repartidor), seis consultas frecuentes (C1 a C6) con su índice, y volumen: ~700 paquetes al día, ~21 000 al mes, 531 colonias del catálogo de SEPOMEX y 100 000 paquetes sintéticos para pruebas.

**Modelo relacional** ([db/esquema/001_tablas.sql](../../db/esquema/001_tablas.sql), [docs/bd/modelo-relacional.md](../bd/modelo-relacional.md)). Tablas normalizadas con llaves primarias y foráneas: zona, colonia, destinatario, paquete, repartidor, ruta, asignación, entrega, manifiesto y usuario. La llave de `paquete` es `(zona_id, paquete_id)` porque PostgreSQL exige que la llave de una tabla particionada incluya la columna de partición; la colonia se liga con una llave foránea compuesta `(colonia_id, zona_id)`, así un paquete nunca puede quedar en una zona distinta a la de su colonia. El catálogo real tiene colonias con el mismo nombre dentro del mismo código postal (por ejemplo, San Marcos y Triana con distinto tipo de asentamiento), por eso la restricción única de colonia incluye el tipo de asentamiento.

**Lógica en la base** ([db/esquema/](../../db/esquema/)). Procedimiento `asignar_paquete` (valida capacidad del repartidor y estado del paquete en una sola transacción), funciones `zona_de_colonia` y `carga_repartidor`, y 4 triggers: historial de estados, reglas de transición (solo un paquete en ruta se puede entregar), fecha de actualización y validación de la entrega. Las pruebas SQL están en `db/pruebas/`.

**Arquitectura distribuida y CAP** ([ADR-002](../decisiones/ADR-002-cap.md)). Se eligió **CP con réplica síncrona**: N2 no confirma una escritura hasta que N3 la tiene. Para una entrega confirmada con evidencia, perder datos es peor que esperar unos segundos; si N3 o la red fallan, N2 se congela en escritura en lugar de aceptar cambios que podrían perderse. La salida de emergencia (pasar a asíncrono a mano) está documentada en [prueba-falla.md](../bd/prueba-falla.md).

**Fragmentación** ([ADR-001](../decisiones/ADR-001-shard-key.md), [docs/bd/fragmentacion.md](../bd/fragmentacion.md)). *Horizontal* por zona: `paquete` particionada por lista sobre `zona_id`, con particiones de 9 199 (Centro), 24 063 (Norte), 25 689 (Oriente), 21 881 (Sur) y 19 168 (Poniente) paquetes; entre los cuatro sectores exteriores el más grande es 1.34 veces el más chico, y el Centro es menor a propósito porque solo abarca el primer anillo. Con `WHERE zona_id = 3` PostgreSQL solo lee la partición de Oriente (poda de particiones, `EXPLAIN` en `docs/evidencias/issue-12/`). *Vertical*: los datos personales del destinatario viven en su propia tabla, para cifrarlos y restringirlos sin tocar la operación. El *directorio* `directorio_fragmentos` registra en qué partición y en qué nodo vive cada zona.

**Replicación y prueba de falla** ([ADR-004](../decisiones/ADR-004-replicacion-eleccion.md), [docs/bd/replicacion.md](../bd/replicacion.md), [prueba-falla.md](../bd/prueba-falla.md)). Replicación física en streaming de N2 a N3 por TLS dentro de la VPN. Un vigilante en N1 revisa cada 5 segundos a N2 y a N3; solo promueve N3 cuando **N1 y N3** dejan de ver a N2 en 3 revisiones seguidas, así una partición que aísla solo a N3 no provoca dos primarios. El 3 de diciembre, con las tres laptops por Tailscale, se probaron la réplica síncrona, la partición N2-N3 (N2 se congeló en escritura y siguió al reconectar) y la pérdida de N2 (N3 se promovió y la API siguió escribiendo en él); después N2 se reincorporó como réplica de N3. Las evidencias están en `docs/evidencias/issue-25/`. Para la presentación, la versión 1.1.0 agrega botones del administrador que provocan estas mismas fallas de forma controlada ([demo-fallas.md](../bd/demo-fallas.md)).

**Monitoreo, respaldo y recuperación** ([docs/bd/monitoreo-respaldos.md](../bd/monitoreo-respaldos.md)). El monitoreo mide cada minuto los 4 nodos y lo guarda en MongoDB con caducidad de 7 días; el panel del administrador lo muestra. Respaldos diarios con `pg_dump` y `mongodump`, y una prueba de restauración en una base vacía comparando conteos (`docs/evidencias/issue-39/`).

**Seguridad de la base** ([db/esquema/008_cifrado.sql](../../db/esquema/008_cifrado.sql), [009_roles.sql](../../db/esquema/009_roles.sql), [docs/bd/seguridad-bd.md](../bd/seguridad-bd.md)). Cuentas separadas con mínimo privilegio (la API no puede borrar tablas; la de análisis no lee al destinatario), TLS 1.3 en todas las conexiones con verificación completa del certificado, teléfono y dirección cifrados con pgcrypto, y seudonimización de destinatarios a los 30 días (`013_limpieza.sql`).

**MongoDB para análisis** ([docs/bd/mongodb.md](../bd/mongodb.md)). Colecciones `eventos`, `ubicaciones` (índice `2dsphere`), `incidencias`, `analisis` y `monitoreo`. Un ETL extrae de la réplica con la cuenta de solo lectura, arma documentos que no necesitan uniones y carga en lotes de 5 000; no copia datos personales.

### 1.4 Conclusiones

El objetivo se cumplió: la base es correcta, está distribuida con una postura decidida y sobrevivió a la pérdida de un nodo. La prueba más clara fue la del 3 de diciembre con las tres laptops: al cortar N2, N3 se promovió y la API siguió escribiendo sin perder ninguna entrega confirmada. Lo más difícil fue aceptar el costo de elegir CP: cuando N3 o la red fallan, N2 deja de escribir, y tuvimos que documentar cómo salir de ese estado a mano. También aprendimos que la llave de partición condiciona todo el modelo, desde la llave primaria de `paquete` hasta la llave foránea con la colonia. Para la etapa de inversión, el directorio de fragmentos permite mover zonas a otros servidores sin cambiar la app.

### 1.5 Bibliografía

- Özsu, M. T. y Valduriez, P. (2020). *Principles of Distributed Database Systems* (4.ª ed.). Springer.
- Brewer, E. (2012). CAP twelve years later: How the "rules" have changed. *Computer, 45*(2), 23-29.
- Elmasri, R. y Navathe, S. B. (2016). *Fundamentals of Database Systems* (7.ª ed.). Pearson.
- PostgreSQL Global Development Group. (2026). *PostgreSQL 16 Documentation*: Table Partitioning; High Availability, Load Balancing, and Replication; pgcrypto. https://www.postgresql.org/docs/16/
- MongoDB, Inc. (2026). *MongoDB Manual*: Data Modeling, 2dsphere Indexes, TTL Indexes. https://www.mongodb.com/docs/manual/
- Servicio Postal Mexicano. (2026). *Catálogo Nacional de Códigos Postales*. https://www.correosdemexico.gob.mx/

---

## 2. Programación Python

### 2.1 Presentación

Apartado de los servicios en Python: la API REST, el dominio con programación orientada a objetos, la carga y limpieza de manifiestos, el acceso a PostgreSQL y MongoDB, el generador de datos sintéticos, el análisis con gráficas y la integración continua. Responsables: Juan Jesús Vázquez Martín del Campo (API), Tadeo Andrade Sustaita (generador y analítica) y José Arturo Picazo Zaragoza (vigilante y servicios de infraestructura).

### 2.2 Introducción

Python es la capa que une todo: recibe a la app por la API, aplica las reglas del negocio, habla con las dos bases y produce los reportes. El objetivo fue un paquete con módulos claros, manejo de errores explícito, pruebas automáticas que corren en cada cambio y una revisión de seguridad del código y de las dependencias antes de integrar.

### 2.3 Contenido

**Estructura** ([servicios/](../../servicios/)). Un paquete instalable (`pyproject.toml`) con 9 subpaquetes: `api`, `dominio`, `datos`, `analisis`, `generador`, `limpieza`, `monitoreo`, `vigilante` y `demo`. Entorno virtual por integrante, estilo PEP 8 verificado con ruff, y versiones fijas de cada dependencia desde la 1.0.0.

**Errores y pruebas.** Bloques `try-except-else-finally` completos en el acceso a datos (`datos/paquetes.py`: confirma la transacción en `else` y cierra en `finally`), 8 excepciones propias en `dominio/errores.py` que la API traduce a códigos HTTP claros, y **237 pruebas de pytest** con **91 % de cobertura** (mínimo exigido: 60 %), medida en el CI (`docs/evidencias/issue-49/`).

**Archivos** ([datos/importadores.py](../../servicios/src/zonalia/datos/importadores.py)). Manifiestos CSV y JSON leídos con `with`; pandas limpia espacios, normaliza códigos postales, quita guías repetidas y separa los renglones rechazados con su motivo.

**Orientación a objetos** ([dominio/modelos.py](../../servicios/src/zonalia/dominio/modelos.py), [datos/importadores.py](../../servicios/src/zonalia/datos/importadores.py)). Clases con *type hints*; un importador base abstracto (`ImportadorManifiesto`) con subclases por formato (`ImportadorCSV`, `ImportadorJSON`) (herencia y polimorfismo: la API llama al mismo método sin saber si es CSV o JSON) y repositorios inyectados con `Depends`, que permiten probar la API sin base (principios de responsabilidad única e inversión de dependencias).

**Bases de datos.** PostgreSQL con psycopg 3 (DB-API 2.0), consultas siempre parametrizadas y transacciones con `commit` y `rollback`; MongoDB con pymongo para eventos, reportes y monitoreo.

**Generador de datos sintéticos** ([generador/generar.py](../../servicios/src/zonalia/generador/generar.py)). 100 000 paquetes con Faker y semilla fija (2026): mismos datos en cada máquina, distribuidos por zona según las colonias reales del catálogo.

**Análisis y gráficas** ([docs/analisis/](../analisis/)). 4 gráficas de Matplotlib sobre 99 810 entregas: paquetes por día y zona, porcentaje de entrega al primer intento por zona (de 87.8 % a 88.3 %), minutos por entrega por repartidor y fallas por colonia. El proceso está descrito en [docs/analisis/README.md](../analisis/README.md) y los números en [resumen.md](../analisis/resumen.md).

**Integración continua** ([.github/workflows/ci.yml](../../.github/workflows/ci.yml)). En cada push y PR: ruff (estilo), bandit (seguridad del código), pytest con cobertura mínima, pip-audit (vulnerabilidades en dependencias) y, para la app, `flutter analyze` y `flutter test`. Las actions están fijadas por SHA y Dependabot propone actualizaciones cada semana.

### 2.4 Conclusiones

Python resultó la capa adecuada para unir la app, las dos bases y los reportes en un solo paquete con módulos claros. Las 237 pruebas con 91 % de cobertura y el CI en cada PR nos dieron confianza para cambiar código hasta el último día sin romper lo que ya funcionaba. Lo más difícil fue el manejo de dependencias: una versión nueva de una librería rompió 114 pruebas en una instalación limpia, y eso nos enseñó a fijar versiones y a dejar que Dependabot proponga los cambios. Separar el dominio, los repositorios y la API con inyección de dependencias nos permitió probar la API sin base de datos. Como mejora, agregaríamos pruebas de carga para medir cuántas entregas por minuto aguanta la API.

### 2.5 Bibliografía

- Python Software Foundation. (2026). *The Python Tutorial* y *PEP 8 – Style Guide for Python Code*. https://docs.python.org/3.12/
- Ramírez, S. (2026). *FastAPI documentation*. https://fastapi.tiangolo.com/
- The pandas development team. (2026). *pandas documentation*. https://pandas.pydata.org/docs/
- Hunter, J. D. (2007). Matplotlib: A 2D graphics environment. *Computing in Science & Engineering, 9*(3), 90-95.
- Psycopg Team. (2026). *Psycopg 3 documentation*. https://www.psycopg.org/psycopg3/docs/
- Martin, R. C. (2017). *Clean Architecture*. Prentice Hall.
- Okken, B. (2022). *Python Testing with pytest* (2.ª ed.). Pragmatic Bookshelf.

---

## 3. Programación de Dispositivos Móviles

### 3.1 Presentación

Apartado de la aplicación Flutter de Zonalia para Android, web y Windows: pantallas, manejo de estado, recursos del dispositivo, almacenamiento local, consumo de la API, diseño y entregables de las tres plataformas. Responsable principal: Juan Jesús Vázquez Martín del Campo.

### 3.2 Introducción

El repartidor trabaja en la calle con datos móviles; el supervisor y el administrador, en una computadora del centro. Una sola base de código en Flutter cubre los dos mundos: Android para el repartidor, web y Windows para la oficina. Los retos fueron que ninguna entrega se pierda sin señal, que la evidencia (foto y ubicación) se tome con permisos y con una alternativa si se niegan, y que la app confíe en el certificado interno del equipo sin desactivar la validación.

### 3.3 Contenido

**Pantallas y diseño** ([app/lib/ui/](../../app/lib/ui/)). Login, Inicio (4 números del día y estado de los nodos), Paquetes (asignación), Manifiesto (importación), Mapa (entregas y ruta recorrida numerada), Reportes, Usuarios, Demo de fallas y, para el repartidor, Mis entregas, detalle de la parada y confirmación. Material 3 con la paleta del logo y colores fijos por estado (verde entregado, ámbar en ruta, rojo fallido, gris por asignar); navegación inferior en el teléfono y riel lateral en escritorio (`marco_adaptable.dart`); tour guiado por rol con el botón "Ver tutorial".

**Estado y componentes** ([ADR-006](../decisiones/ADR-006-estado-persistencia-flutter.md)). `provider` con `ChangeNotifier` para la sesión, la ruta del día y la cola de confirmaciones; componentes reutilizables (logo dinámico, etiqueta de estado, marco adaptable, tour).

**Recursos del dispositivo** ([app/lib/core/dispositivo/](../../app/lib/core/dispositivo/)). Cámara para la foto de la entrega y GPS para la ubicación, con permisos pedidos al momento; si el usuario los niega, puede escribir la ubicación a mano y la app lo explica.

**Almacenamiento local y conexión** ([app/lib/core/local/](../../app/lib/core/local/)). sqflite en Android y Windows y shared_preferences en la web guardan la ruta del día y la cola de confirmaciones: sin señal, la entrega se guarda en el teléfono y se envía sola al volver la red, una sola vez (llave de idempotencia). Desde la 1.1.0, el token de sesión va cifrado con `flutter_secure_storage` (Keystore, DPAPI o WebCrypto). Las llamadas a la API son asíncronas con `http`, en JSON, y los errores se convierten en mensajes claros: sin red, certificado no confiable y sesión expirada.

**HTTPS con la CA del equipo.** En Android, Flutter no usa los certificados que el usuario instala; por eso la app se compila con la CA de Zonalia (`ZONALIA_CA`) y la agrega a su contexto de seguridad sin apagar la verificación del certificado.

**Pruebas y entregables.** 104 pruebas de widgets (`app/test/`) que corren en el CI. El CI compila la APK, la app de Windows y la web; cada versión se publica en [Releases](https://github.com/ProyectoUltimaMilla/Zonalia/releases) con los tres archivos y la dirección de la web. Las pruebas funcionales en las tres plataformas están en `docs/evidencias/issue-50/`.

### 3.4 Conclusiones

Con una sola base de código en Flutter cubrimos Android para el repartidor y web y Windows para la oficina. El objetivo de que ninguna entrega se pierda sin señal se cumplió con la cola local que envía las confirmaciones al volver la red, una sola vez. Lo más difícil fue el HTTPS con nuestra propia CA: descubrimos que en Android Flutter no usa los certificados que instala el usuario, y lo resolvimos sin apagar la validación. También aprendimos a manejar los permisos de cámara y ubicación con una alternativa clara cuando el usuario los niega. Como siguiente paso, publicaríamos la app en una tienda y agregaríamos notificaciones para avisar al repartidor de cambios en su ruta.

### 3.5 Bibliografía

- Google. (2026). *Flutter documentation*: State management, Networking, Persistence, Platform integration. https://docs.flutter.dev/
- Google. (2026). *Material Design 3*. https://m3.material.io/
- Google. (2026). *Android Developers: Request runtime permissions*. https://developer.android.com/training/permissions/requesting
- Windmill, E. (2020). *Flutter in Action*. Manning.
- Pub.dev. (2026). Documentación de `provider`, `sqflite`, `geolocator`, `image_picker`, `flutter_map` y `flutter_secure_storage`. https://pub.dev/

---

## 4. Seguridad en Sistemas de Cómputo I

### 4.1 Presentación

Apartado de la seguridad de Zonalia: análisis de riesgos con la IA como factor, comunicaciones seguras, control de acceso en red y en la API, bitácoras, criptografía aplicada, hardening de los nodos, detección de intrusos, hackeo ético y marco legal. Responsables: Hugo Vázquez Hernandez (auditoría, IDS y hackeo ético) y José Arturo Picazo Zaragoza (infraestructura segura).

### 4.2 Introducción

Zonalia guarda datos personales de destinatarios y evidencias de entrega, y corre en laptops personales unidas por internet. La defensa se diseñó por capas ([ADR-005](../decisiones/ADR-005-controles-seguridad.md)): cada control sale de un riesgo concreto del análisis, y cada uno se comprobó con una prueba o un escaneo.

### 4.3 Contenido

**Análisis de riesgos** ([docs/seguridad/riesgos.md](../seguridad/riesgos.md)). 16 riesgos con su activo, pilar (confidencialidad, integridad o disponibilidad), probabilidad, impacto y control. Tres de ellos (R14 a R16) tratan a la IA como factor: dependencias inventadas, secretos compartidos con la IA y código sin revisión.

**Comunicaciones seguras.** HTTPS con TLS en Nginx para la app y la web; TLS 1.3 con verificación completa entre la API y PostgreSQL; VPN de Tailscale (WireGuard) entre nodos con IP fijas y una política de acceso que solo deja pasar lo necesario ([infra/vpn/](../../infra/vpn/)); SSH solo con llave, sin root y con 3 intentos ([infra/ssh/](../../infra/ssh/)).

**Control de acceso.** Firewall por nodo con bloqueo por omisión y ACL por puerto y origen (pf en macOS, Firewall de Windows; [infra/firewall/](../../infra/firewall/)); NAT de Docker que solo publica los puertos declarados; roles en la API (admin, supervisor y repartidor) con JWT que caduca, límite de intentos de inicio de sesión y revocación de cuentas.

**Bitácoras** ([bitacora-accesos.md](../seguridad/bitacora-accesos.md), [trafico.md](../seguridad/trafico.md)). Una línea JSON por petición a la API (usuario, rol, ruta, IP, código), conservada 12 meses; captura de tráfico y alertas de Suricata.

**Criptografía aplicada.** Contraseñas con argon2; teléfono y dirección cifrados con pgcrypto (simétrico); cada foto de entrega firmada con Ed25519 y verificable después ([firma-entregas.md](../seguridad/firma-entregas.md)); token de la app en el almacén cifrado del sistema.

**Detección de intrusos.** Suricata en N1 con 53 636 reglas, en modo pasivo sobre el tráfico de Nginx, más reglas propias de Zonalia ([infra/ids/](../../infra/ids/)).

**Hackeo ético** ([hackeo-etico.md](../seguridad/hackeo-etico.md)). OWASP ZAP sobre la web y sobre la API (4 860 peticiones del escaneo activo): 0 alertas altas y 1 media (falta de CSP), que se corrigió (#121). Nmap desde fuera y desde dentro de la VPN confirmó que cada nodo solo responde en sus puertos. Los hallazgos de la revisión de inyección y autenticación (#92 a #96: tamaño del login, operadores en el manifiesto JSON, fórmulas en el archivo de rechazados, límite de intentos y cuentas dadas de baja) se corrigieron con pruebas ([inyeccion.md](../seguridad/inyeccion.md)).

**Hardening medido** ([hardening.md](../seguridad/hardening.md)). Controles: firewall, SSH con llave, contenedores sin root, mínimo privilegio en la base, cifrado de disco (FileVault o BitLocker) e IDS. Medición antes y después por sistema: Lynis en la Mac de N2 (de 70 a 73 sobre 100) y HardeningKitty en las laptops de Windows, con la lista oficial completa de 418 revisiones antes y después de aplicar 98 ajustes seguros. Los resultados de cada laptop están en `hardening.md` y en `docs/evidencias/issue-142/`; donde una laptop no se pudo medir, se dice así y no se atribuye ninguna mejora.

#### Por qué los nodos no corren en Linux

Los *Lineamientos* piden hardening de servidores Linux. Los nodos de Zonalia son las laptops personales del equipo (una Mac y dos Windows), y no tienen Linux instalado. La decisión se tomó así:

1. **Restricción real del proyecto.** No hay presupuesto para servidores: los nodos son las laptops que cada integrante usa a diario para todas sus materias. Reinstalarlas con Linux o hacer arranque dual ponía en riesgo su información y su trabajo de otras materias, y dejaba al equipo sin computadora si algo fallaba a mitad del semestre.
2. **Las máquinas virtuales se evaluaron y se descartaron.** Una VM Linux por laptop agregaba otra capa de red que tendría que salir por la red de la universidad, que aísla a los clientes (ADR-003), y restaba memoria a laptops que también corren Docker. Docker Desktop ya resuelve lo mismo con una VM Linux ligera que administra él mismo (punto 3).
3. **El software de servidor sí corre en Linux.** Docker Desktop ejecuta todos los contenedores dentro de una máquina virtual Linux (WSL 2 en Windows, LinuxKit en macOS). PostgreSQL, MongoDB, Nginx, la API, el vigilante y Suricata corren sobre imágenes Linux oficiales (Debian y Alpine). El endurecimiento se aplicó en esa capa: imágenes mínimas, la API con un usuario sin privilegios, puertos publicados solo donde hace falta y, en el agente de la demostración, disco de solo lectura y sin capacidades.
4. **El sistema anfitrión también se endureció y se midió con la herramienta que le corresponde.** Lynis audita macOS pero no Windows; HardeningKitty aplica las guías de Microsoft y CIS en Windows. Medir cada sistema con su herramienta da una mejora comparable dentro de cada laptop (ADR-005), aunque los puntajes de las dos herramientas no se comparan entre sí.
5. **El paso a Linux no cambia el sistema.** Para la etapa de inversión, el mismo `compose.yaml` con sus perfiles por nodo se despliega en servidores Linux sin tocar el código, y el hardening del anfitrión se mide con Lynis.

**Marco legal** ([marco-legal.md](../seguridad/marco-legal.md)). Ley Federal de Protección de Datos Personales en Posesión de los Particulares: aviso de privacidad, finalidad limitada (entregar el paquete), conservación de 30 días para los datos del destinatario y 12 meses para la bitácora, y medidas de seguridad técnicas, administrativas y físicas.

### 4.4 Conclusiones

La defensa por capas funcionó porque cada control salió de un riesgo concreto del análisis y se comprobó con una prueba o un escaneo. El escaneo de ZAP terminó sin alertas altas y la única media (falta de CSP) se corrigió; Nmap confirmó que cada nodo solo responde en sus puertos. Lo más difícil fue endurecer laptops personales que usamos para todo, sin dejarlas sin red: el firewall nos quitó internet una vez y por eso agregamos un modo para quitar las reglas. Medir antes y después con Lynis y HardeningKitty nos enseñó a no atribuir mejoras que no se midieron. Para la etapa de inversión, los nodos pasarían a servidores Linux dedicados y se medirían con Lynis.

### 4.5 Bibliografía

- Stallings, W. y Brown, L. (2023). *Computer Security: Principles and Practice* (5.ª ed.). Pearson.
- OWASP Foundation. (2021). *OWASP Top 10*. https://owasp.org/Top10/
- National Institute of Standards and Technology. (2008). *SP 800-123: Guide to General Server Security*. https://csrc.nist.gov/pubs/sp/800/123/final
- Center for Internet Security. (2026). *CIS Benchmarks* (Microsoft Windows y Apple macOS). https://www.cisecurity.org/cis-benchmarks
- scip AG. (2026). *HardeningKitty* (versión 0.9.4). https://github.com/scipag/HardeningKitty
- CISOfy. (2026). *Lynis* (versión 3.1). https://cisofy.com/lynis/
- Open Information Security Foundation. (2026). *Suricata User Guide*. https://docs.suricata.io/
- Tailscale Inc. (2026). *Tailscale documentation*: ACLs, IP addresses. https://tailscale.com/kb
- Cámara de Diputados del H. Congreso de la Unión. (2025). *Ley Federal de Protección de Datos Personales en Posesión de los Particulares*. Diario Oficial de la Federación.

---

## 5. Uso de inteligencia artificial

Este apartado resume la [bitácora de IA](../bitacora-ia.md) (74 registros hasta el 4 de diciembre, más los del 5 de diciembre) y la carta de uso de IA. Se usaron Claude, ChatGPT, Gemini y Codex. Todo lo que se integró pasó por un PR aprobado por un integrante distinto a su autor, y los commits con IA lo indican con `IA: asistido` o `IA: generado y revisado`.

### En qué se usó

| Área | Uso | Nivel (5.2) |
| --- | --- | --- |
| Base de datos | Borradores de SQL (tablas, índices, procedimiento, triggers, roles, cifrado), configuración de replicación y del vigilante | Con verificación |
| Python | Esqueleto de la API, repositorios, importadores, ETL, generador y pruebas | Libre y con verificación |
| App | Widgets, pantallas, cola sin señal, cliente HTTPS con la CA del equipo, almacenamiento seguro | Libre y con verificación |
| Seguridad e infraestructura | Reglas de firewall, TLS, SSH, Tailscale, scripts de medición de hardening | Con verificación |
| Documentación | Redacción técnica de README, guías y documentos de `docs/` | Libre |
| Organización | Plan de trabajo, issues y guías paso a paso para cada integrante | Libre |

Las decisiones de diseño (shard key, postura CAP, distribución de nodos, controles de seguridad, zonas de la ciudad) las tomó el equipo; la IA solo propuso alternativas y redactó a partir de lo decidido ([docs/decisiones/](../decisiones/)). El marco legal lo redactó Hugo con apoyo de ChatGPT y revisión, como está declarado en la bitácora.

### Qué funcionó

- **Código con pruebas desde el principio.** Pedir el código junto con sus pruebas hizo que cada PR llegara con evidencia: 237 pruebas de Python y 104 de la app.
- **Explicaciones para defender lo hecho.** Cada guía explicaba el porqué de cada decisión, para que cualquiera del equipo pudiera defenderla.
- **Revisiones de seguridad.** La IA ayudó a preparar el escaneo con ZAP, la revisión de dependencias y la medición de hardening, y a interpretar los resultados.

### Qué falló

- **Versiones que cambian.** Una versión nueva de `opentelemetry-api` (4 dic) rompió 114 pruebas en una instalación limpia; la IA no lo podía prever. Se corrigió fijando versiones y ahora Dependabot avisa con un PR.
- **Supuestos de plataforma.** Se asumió que Android aceptaría la CA instalada por el usuario; Flutter no la usa. Se resolvió compilando la CA dentro de la app. También se asumió que Lynis servía en Windows; no corre ahí y se cambió a HardeningKitty.
- **Detalles de despliegue.** Variables con formato incorrecto (la CA en varias líneas en vez de base64), permisos de la llave de firma dentro del contenedor y la web en blanco al compilar con recursos externos (CDN) aparecieron solo al probar en las laptops reales.
- **Instrucciones contra las reglas del propio repositorio.** Algunas propuestas chocaban con lo que ya habíamos decidido (por ejemplo, dónde va una fila de la bitácora); el equipo las detectó al revisar y se corrigieron antes de integrar.

### Cómo se verificó

- **Integración continua** en cada PR: ruff, bandit, pytest con cobertura mínima de 60 % (real: 91 %), pip-audit, `flutter analyze` y `flutter test`.
- **Revisión humana obligatoria:** ningún cambio entró a `main` sin la aprobación de otro integrante.
- **Pruebas en vivo:** prueba de falla con tres laptops el 3 de diciembre, escaneos de ZAP y Nmap, y la app probada en Android, Windows y web.
- **Documentación oficial:** cada paquete nuevo se revisó en PyPI o pub.dev (publicador y avisos de seguridad) antes de agregarlo ([dependencias.md](../seguridad/dependencias.md)).

---

## Conclusiones generales

Zonalia resuelve un problema real del centro de distribución: saber en tiempo real qué se entregó, qué falló y por qué, con evidencia confiable de cada entrega. Las cuatro materias se conectaron en un mismo sistema: la base distribuida guarda la operación, Python la expone y la analiza, la app la lleva a la calle y la seguridad la protege. Trabajar con issues, PR revisados por otro integrante y CI nos obligó a documentar cada decisión y a poder defenderla. La IA aceleró el trabajo, pero cada resultado se verificó con pruebas y revisión humana, y las decisiones de diseño las tomamos nosotros. El siguiente paso es llevar el mismo sistema a servidores propios y probarlo con la operación real del centro.
