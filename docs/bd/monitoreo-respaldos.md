# Monitoreo de nodos (#32)

## Qué hace

El servicio `monitor` corre en **N4** (perfil `n4` del compose) y cada minuto mide los 4 nodos. Cada medición se guarda en la colección `monitoreo` de MongoDB. El administrador la consulta con `GET /monitoreo`.

| Nodo | Qué se mide | Cómo |
| --- | --- | --- |
| N1 | Si la API responde y cuánto tarda | `GET https://10.10.0.1/health`, verificando el certificado con la CA interna |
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

Con la base, la API y MongoDB en local y N3 apuntando a una IP que no existe, una medición dio `N1=arriba N2=arriba N3=CAIDO N4=arriba`, y `GET /monitoreo` mostró a N3 como `caido` con motivo `ConnectionTimeout`. La prueba con las 4 laptops (apagar un nodo y verlo caído) se hace el lunes 30 en persona.
