# Pruebas de inyección SQL y NoSQL (#37)

Las pruebas están en `servicios/tests/test_inyeccion.py` y corren en la CI con las demás. Atacan las cuatro entradas que pide el issue: login, filtros de paquetes, manifiesto y confirmación de entregas.

## Qué se probó

| Entrada | Ataques | Resultado esperado | Resultado |
| --- | --- | --- | --- |
| `POST /auth/login` | 7 ataques SQL (`' OR '1'='1`, `admin'--`, `UNION SELECT`, `DROP TABLE`, `pg_sleep`) en usuario y contraseña | `401` o `422`; el texto llega igual al repositorio | Pasa |
| `POST /auth/login` | Operadores de MongoDB en lugar de texto (`{"$ne": null}`, `{"$gt": ""}`, `{"$where": ...}`, listas) | `422` | Pasa |
| `POST /auth/login` | Contraseña de 1 MB | `422` | Pasa tras el arreglo (hallazgo 1, #92) |
| `GET /paquetes` | SQL en `estado`, `zona_id` y `limite`; un objeto JSON en `estado` | `422` | Pasa |
| Repositorios | El texto del usuario nunca aparece dentro del SQL, solo como parámetro | Se revisa la consulta que se manda | Pasa |
| Manifiesto (#22) | SQL dentro de destinatario y referencias | Se guarda como texto | Pasa |
| Manifiesto JSON | Operadores de MongoDB y listas como valor de `guia` | El archivo se rechaza | Pasa tras el arreglo (hallazgo 2, #93) |
| Archivo de rechazados | Celdas con `=HYPERLINK(...)` y `+1+1` | Se guardan con `'` delante | Pasa tras el arreglo (hallazgo 3, #94) |
| `POST /entregas` | SQL en `paquete_id`, `zona_id`, `clave_idempotencia`, `resultado` y `latitud` | `422`, no llega al repositorio | Pasa |
| `POST /entregas` | `{"$gt": ""}` en el motivo, que va a MongoDB | Llega a MongoDB como texto | Pasa |
| Base real | Los 7 ataques contra `usuario` y `paquete` con la cuenta de la API | No encuentran a nadie, no borran nada y las tablas siguen | Pasa (2 pruebas aprobadas) |

Las dos pruebas contra la base real se saltan en la CI porque ahí no hay base. Ambas se ejecutaron satisfactoriamente contra PostgreSQL 16 local. Se corren así, desde `servicios/` y con la base local levantada. Las primeras líneas cargan el `.env` en esa terminal y apuntan a la base publicada en `localhost`, con TLS y la CA:

```powershell
Get-Content ..\.env | Where-Object { $_ -match '^[A-Z_]+=' } | ForEach-Object { $k, $v = $_ -split '=', 2; Set-Item "env:$k" $v }
$env:POSTGRES_HOSTS = "localhost"
$env:POSTGRES_SSLROOTCERT = "..\infra\tls\certs\ca.crt"
$env:ZONALIA_PRUEBA_BD = "1"
pytest tests/test_inyeccion.py -k bd_real
```

Al terminar, cierra esa terminal: las variables solo viven ahí.

## Por qué no hay inyección SQL

Todas las consultas usan parámetros de psycopg (`%s` o `%(nombre)s`): PostgreSQL recibe el SQL y los valores por separado, así que `' OR '1'='1` se compara como un texto y nunca se ejecuta. Donde el nombre de una columna cambia (editar usuario, #28), sale de una lista fija y se escribe con `sql.Identifier`. Además, los privilegios restringidos de la cuenta de la API (#33) reducen el impacto potencial de una vulnerabilidad. En las pruebas contra PostgreSQL, los intentos de inyección no permitieron acceder a registros indebidos ni eliminar datos.

## Por qué no hay inyección NoSQL

FastAPI valida cada campo con su tipo: si se espera un texto y llega `{"$ne": null}`, responde `422` antes de tocar nada. Lo que se guarda en MongoDB (eventos de entrega, monitoreo) se arma en el código con valores ya validados; nunca se usa lo que manda el usuario como filtro de una consulta.

## Hallazgos y su arreglo

| # | Hallazgo | Riesgo | Arreglo | Issue |
| --- | --- | --- | --- | --- |
| 1 | El login aceptaba usuario y contraseña de cualquier tamaño | Con contraseñas de 1 MB, cada intento pone a argon2 a trabajar: se puede saturar la API | `max_length` de 30 y 128 en `DatosLogin` | #92 |
| 2 | El manifiesto JSON aceptaba objetos y listas como valores | `{"$gt": ""}` llegaba como texto basura a la base y, si un día se usara como filtro en MongoDB, sería un operador | `ImportadorJSON` rechaza el archivo si un valor no es texto ni número | #93 |
| 3 | El archivo de rechazados guardaba las celdas tal cual | Inyección de fórmulas: al abrirlo en Excel, `=HYPERLINK(...)` se ejecuta | `neutralizar_formula` pone `'` delante de `= + - @` | #94 |

## Hallazgos de seguridad fuera de la inyección

Al revisar el login aparecieron dos cosas que no son inyección pero había que atender. Ambas se confirmaron mediante inspección estática, cada una con su issue `bug`, y se corrigieron el 30 nov:

- **Sin límite de intentos de login (#95).** **Corregido el 30 nov.** Antes de consultar la base o usar Argon2, la API reserva capacidad por usuario e IP. Cuenta los fallos de los últimos 15 minutos y los intentos en curso, con topes de 5 por usuario y 20 por IP. Si se agota la capacidad, responde `429` con `Retry-After`. Un login correcto limpia los fallos del usuario y conserva los de la IP y las reservas pendientes. Nginx limita solo `POST /auth/login` a 10 peticiones por minuto por IP, con 5 de colchón. La regla de Suricata del #31 sigue avisando de los intentos seguidos. Pruebas en `servicios/tests/test_limite_intentos.py`.
  - La API mantiene el estado en memoria de un solo proceso y lo pierde al reiniciar. Las claves sin fallos vigentes ni reservas se eliminan durante el login. Con la configuración predeterminada, una autenticación activa una revisión de claves global hasta una vez por minuto. Si cesa el tráfico de login, la limpieza se reanuda con el siguiente intento.
  - No hay un tope global de claves. El uso de memoria depende de cuántos usuarios e IP distintos aparezcan durante la ventana y de los intentos que sigan en curso. Si ese volumen exige una cota, hay que rechazar nuevas claves al llenarla para conservar las activas. Varios workers o réplicas requieren almacenamiento compartido con expiración y reservas atómicas. Para conservar el historial tras reinicios, ese estado debe ser persistente.
- **Un usuario dado de baja conservaba su token hasta 8 horas (#96).** El token se revisaba por su firma y su caducidad, pero no se volvía a consultar si el usuario seguía activo. **Corregido el 30 nov:** en cada petición la API consulta `usuario.activo` por llave primaria (`cuenta_activa` en `seguridad.py`); una cuenta dada de baja recibe `401 Tu cuenta está desactivada` desde la siguiente petición, y si la base no responde la API contesta `503` en lugar de dejar pasar. Pruebas en `servicios/tests/test_cuenta_desactivada.py`.

## Resultados reales

- Antes de los arreglos, las pruebas específicas dieron 25 aprobadas, 6 fallidas y 2 omitidas. [Evidencia](../evidencias/issue-37/2026-11-29_issue-37_local_antes-de-arreglar.txt)
- Después de los arreglos, pasaron 31 pruebas específicas. La suite completa dio 133 aprobadas, 0 fallidas, 2 omitidas y una cobertura del 89.27 %. Ruff y Bandit pasaron, y la comprobación de formato indicó que los 50 archivos estaban correctamente formateados. [Evidencia de la suite completa](../evidencias/issue-37/2026-11-29_issue-37_local_despues-de-arreglar.txt)
- En PostgreSQL 16 local, la ejecución dio 2 pruebas aprobadas, 31 deseleccionadas, 0 fallidas y 1 advertencia en 57.04 segundos. Entre la suite completa y esta ejecución se aprobaron 135 pruebas. [Evidencia de PostgreSQL local](../evidencias/issue-37/2026-11-29_issue-37_local_bd-real.txt)
