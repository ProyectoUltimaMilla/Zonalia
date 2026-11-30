# Pruebas de inyección SQL y NoSQL (#37)

Las pruebas están en `servicios/tests/test_inyeccion.py` y corren en la CI con las demás. Atacan las cuatro entradas que pide el issue: login, filtros de paquetes, manifiesto y confirmación de entregas.

## Qué se probó

| Entrada | Ataques | Resultado esperado | Resultado |
| --- | --- | --- | --- |
| `POST /auth/login` | 7 ataques SQL (`' OR '1'='1`, `admin'--`, `UNION SELECT`, `DROP TABLE`, `pg_sleep`) en usuario y contraseña | `401` o `422`; el texto llega igual al repositorio | Pasa |
| `POST /auth/login` | Operadores de MongoDB en lugar de texto (`{"$ne": null}`, `{"$gt": ""}`, `{"$where": ...}`, listas) | `422` | Pasa |
| `POST /auth/login` | Contraseña de 1 MB | `422` | **Fallaba** (hallazgo 1) |
| `GET /paquetes` | SQL en `estado`, `zona_id` y `limite`; un objeto JSON en `estado` | `422` | Pasa |
| Repositorios | El texto del usuario nunca aparece dentro del SQL, solo como parámetro | Se revisa la consulta que se manda | Pasa |
| Manifiesto (#22) | SQL dentro de destinatario y referencias | Se guarda como texto | Pasa |
| Manifiesto JSON | Operadores de MongoDB y listas como valor de `guia` | El archivo se rechaza | **Fallaba** (hallazgo 2) |
| Archivo de rechazados | Celdas con `=HYPERLINK(...)` y `+1+1` | Se guardan con `'` delante | **Fallaba** (hallazgo 3) |
| `POST /entregas` | SQL en `paquete_id`, `zona_id`, `clave_idempotencia`, `resultado` y `latitud` | `422`, no llega al repositorio | Pasa |
| `POST /entregas` | `{"$gt": ""}` en el motivo, que va a MongoDB | Llega a MongoDB como texto | Pasa |
| Base real | Los 7 ataques contra `usuario` y `paquete` con la cuenta de la API | No encuentran a nadie, no borran nada y las tablas siguen | Pasa |

Las dos pruebas contra la base real se saltan en la CI porque ahí no hay base. Se corren así, desde `servicios/` y con la base local levantada. Las primeras líneas cargan el `.env` en esa terminal y apuntan a la base publicada en `localhost`, con TLS y la CA:

```powershell
Get-Content ..\.env | Where-Object { $_ -match '^[A-Z_]+=' } | ForEach-Object { $k, $v = $_ -split '=', 2; Set-Item "env:$k" $v }
$env:POSTGRES_HOSTS = "localhost"
$env:POSTGRES_SSLROOTCERT = "..\infra\tls\certs\ca.crt"
$env:ZONALIA_PRUEBA_BD = "1"
pytest tests/test_inyeccion.py -k bd_real
```

Al terminar, cierra esa terminal: las variables solo viven ahí.

## Por qué no hay inyección SQL

Todas las consultas usan parámetros de psycopg (`%s` o `%(nombre)s`): PostgreSQL recibe el SQL y los valores por separado, así que `' OR '1'='1` se compara como un texto y nunca se ejecuta. Donde el nombre de una columna cambia (editar usuario, #28), sale de una lista fija y se escribe con `sql.Identifier`. Además, la cuenta de la API no puede borrar ni crear tablas (#33): aunque una inyección pasara, `DROP TABLE` y `DELETE` fallarían.

## Por qué no hay inyección NoSQL

FastAPI valida cada campo con su tipo: si se espera un texto y llega `{"$ne": null}`, responde `422` antes de tocar nada. Lo que se guarda en MongoDB (eventos de entrega, monitoreo) se arma en el código con valores ya validados; nunca se usa lo que manda el usuario como filtro de una consulta.

## Hallazgos y su arreglo

| # | Hallazgo | Riesgo | Arreglo | Issue |
| --- | --- | --- | --- | --- |
| 1 | El login aceptaba usuario y contraseña de cualquier tamaño | Con contraseñas de 1 MB, cada intento pone a argon2 a trabajar: se puede saturar la API | `max_length` de 30 y 128 en `DatosLogin` | bug abierto por Hugo |
| 2 | El manifiesto JSON aceptaba objetos y listas como valores | `{"$gt": ""}` llegaba como texto basura a la base y, si un día se usara como filtro en MongoDB, sería un operador | `ImportadorJSON` rechaza el archivo si un valor no es texto ni número | bug abierto por Hugo |
| 3 | El archivo de rechazados guardaba las celdas tal cual | Inyección de fórmulas: al abrirlo en Excel, `=HYPERLINK(...)` se ejecuta | `neutralizar_formula` pone `'` delante de `= + - @` | bug abierto por Hugo |

## Hallazgos de seguridad fuera de la inyección

Al revisar el login aparecieron dos cosas que no son inyección pero hay que atender. Cada una queda con su issue `bug`:

- **Sin límite de intentos de login.** Nadie frena a quien prueba contraseñas sin parar. Mientras tanto, la regla de Suricata del #31 avisa cuando hay muchos intentos fallidos seguidos.
- **Un usuario dado de baja conserva su token hasta 8 horas.** El token se revisa por su firma y su caducidad, pero no se vuelve a consultar si el usuario sigue activo.
