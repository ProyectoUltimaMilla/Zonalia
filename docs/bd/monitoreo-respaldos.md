# Monitoreo de nodos (#32)

## Qué hace

El servicio `monitor` corre en **N4** (perfil `n4` del compose) y cada minuto mide los 4 nodos. Cada medición se guarda en la colección `monitoreo` de MongoDB. El administrador la consulta con `GET /monitoreo`.

| Nodo | Qué se mide | Cómo |
| --- | --- | --- |
| N1 | Si la API responde y cuánto tarda | `GET https://nginx/health` (N4 está en la misma máquina que N1, ADR-003), verificando el certificado con la CA interna |
| N2 y N3 | Si responde, si es primario o réplica, conexiones activas, tamaño de la base y retraso de la réplica | Una consulta con la cuenta `zonalia_monitor` (`db/esquema/012_monitor.sql`), que solo tiene `pg_monitor` |
| N4 | Si MongoDB responde, conexiones y tamaño de la base `zonalia` | `serverStatus` y `dbStats` |

El **retraso de la réplica** se lee distinto en cada lado: en el primario es el mayor `replay_lag` de `pg_stat_replication`; en la réplica es cuánto hace que aplicó la última transacción.

## Cómo se decide si un nodo está caído

`GET /monitoreo` regresa siempre los 4 nodos con uno de tres estados:

- `arriba`: la última medición tiene menos de 3 minutos y el nodo respondió.
- `caido`: la última medición tiene menos de 3 minutos y el nodo **no** respondió (trae el `motivo`, por ejemplo `ConnectionTimeout`).
- `sin_datos`: no hay medición o tiene más de 3 minutos. Eso pasa si se cayó el propio monitoreo o la red hacia N4, y no se puede afirmar nada del nodo.

Si MongoDB no responde, el endpoint contesta `503`.

## Cuánto se guarda

Una medición por nodo por minuto son 5 760 documentos al día. Un índice TTL sobre `medido_en` borra lo que tenga más de 7 días, y el índice `(nodo, medido_en)` hace rápida la búsqueda de la última medición de cada nodo.

## Ensayo en una sola laptop (29 nov)

Con la base, la API y MongoDB en local y N3 apuntando a una IP que no existe, una medición dio `N1=arriba N2=arriba N3=CAIDO N4=arriba`, y `GET /monitoreo` mostró a N3 como `caido` con motivo `ConnectionTimeout`. 

Entre laptops (3 dic), la pantalla de monitoreo se abrió en la web y en la app de Windows de release y mostró el estado de los nodos.

# Respaldo y recuperación (#39)

## Por qué hace falta si ya hay réplica

La réplica (#19) protege de que **se caiga una laptop**: N3 tiene todo y el vigilante (#25) la promueve. Pero copia **todo** lo que pasa en N2, también los errores: un `DELETE` equivocado o un manifiesto mal importado se borra o se ensucia en N3 al mismo tiempo. El respaldo es una foto de la base a una hora fija, y con él se puede regresar al estado de ayer.

## Qué se respalda, dónde y cada cuándo

| Qué | Cómo | Cada cuándo | Dónde queda | Servicio del compose |
| --- | --- | --- | --- | --- |
| Base relacional completa | `pg_dump` en formato *custom* (comprimido; se restaura con `pg_restore`) | Diario | `respaldos/AAAA-MM-DD_HHMM_zonalia.dump` en N2 | `respaldo` (perfil `n2`) |
| Base relacional, copia física | `pg_basebackup` (los archivos de datos tal cual, con su WAL) | Domingos | `respaldos/base_AAAA-MM-DD/` en N2 | `respaldo` |
| MongoDB (`zonalia`) | `mongodump` en un solo archivo comprimido | Diario | `respaldos/AAAA-MM-DD_HHMM_mongo.archive.gz` en N4 | `respaldo-mongo` (perfil `n4`) |

- Se guardan **7 días** (`RESPALDO_DIAS`); lo más viejo se borra solo.
- La carpeta `respaldos/` está en `.gitignore`: **nunca se sube** al repo.
- Cada respaldo se escribe con otro nombre y se renombra al terminar, así un respaldo cortado a la mitad nunca parece bueno.
- Una vez por semana, Arturo copia el último `.dump` de N2 a N4 por la VPN (`scp`, con la llave SSH del #34). Así perder la laptop de N2 no se lleva también sus respaldos. Nunca se copian a la nube ni al chat: traen nombres de destinatarios.

## Datos personales en los respaldos

- El teléfono y la dirección del destinatario salen **cifrados** en el respaldo (#33): sin la llave `LLAVE_CIFRADO_DESTINATARIO` no se leen. La llave **no** va en el respaldo; Arturo la guarda aparte (gestor de contraseñas). Si se pierde la llave, el respaldo sirve para todo menos para leer esos dos campos.
- El nombre del destinatario sí sale en claro. Por eso los respaldos solo viven en los nodos y en la copia de N4.
- El marco legal pide anonimizar al destinatario 30 días después de la entrega. Un dato anonimizado desaparece de los respaldos a más tardar 7 días después, cuando se borra el último respaldo que lo tenía.

## Prueba de restauración (en una base vacía, con conteos)

`db/respaldos/restaurar.sh` crea una base **nueva y vacía** (`zonalia_restaurada`), restaura ahí el `.dump` y compara las filas de cada tabla y de cada partición contra la base original (`db/respaldos/conteos.sql`). Nunca toca la base `zonalia`. `restaurar_mongo.sh` hace lo mismo con MongoDB, colección por colección.

Ensayo del 30 nov con los 100 000 paquetes (los tiempos cambian con cada laptop; los de la evidencia son los de la Mac de Arturo):

| Qué | Tamaño | Tiempo | Resultado |
| --- | --- | --- | --- |
| `pg_dump` | 27 MB | 3 s | — |
| `pg_basebackup` | 47 MB | 4 s | — |
| Restaurar el `.dump` en una base vacía | — | 3 s | 19 de 19 conteos iguales (tablas y las 6 particiones) |
| `mongodump` | 9.0 MB | 2 s | — |
| Restaurar MongoDB en una base vacía | — | 12 s | 4 de 4 colecciones iguales (499 240 eventos) |

Las salidas completas están en `docs/evidencias/issue-39/`.

## Recuperación de verdad

| Qué pasó | Qué se hace | Qué se pierde |
| --- | --- | --- |
| Se cae N2 | Nada a mano: el vigilante promueve N3 (#25) | Nada (réplica síncrona, ADR-002) |
| Un error borra o ensucia datos | Se restaura el último `.dump` en `zonalia_restaurada`, se revisa y se copian de ahí las filas buenas | Lo capturado desde el último respaldo (a lo mucho un día) |
| Se pierden N2 y N3 | En otra laptop: `docker compose --profile n2 up -d db`, se copia el `.dump` de N4 a `respaldos/` y `docker compose exec -T db pg_restore -U zonalia_admin -d zonalia --clean --if-exists /respaldos/ARCHIVO.dump` | Lo capturado desde el último respaldo |
| Se pierde N4 | Se levanta MongoDB en otra laptop y se corre el ETL (#29): todo lo analítico sale de PostgreSQL | Las mediciones del monitoreo (solo duran 7 días) |
