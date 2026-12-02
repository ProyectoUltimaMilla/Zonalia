# db

Código SQL de PostgreSQL y catálogos (lineamientos IV-a). Responsable principal: Arturo.

| Carpeta | Contenido | Issue | Responsable |
| --- | --- | --- | --- |
| `esquema/` | Tablas, llaves e índices (`001`, `002`), historial, funciones, procedimiento y triggers (`003` a `006`), particiones por zona (`007`), cifrado del destinatario (`008`), cuentas separadas (`009`), cuenta del vigilante (`010`), evidencia de entregas (`011`), cuenta del monitoreo (`012`) y limpieza de datos personales (`013`). PostgreSQL los corre en orden la primera vez que arranca | #5, #11, #12, #33, #25, #27, #32, #104 | Arturo, Jesús, Hugo, Tadeo |
| `fragmentos/` | `directorio.sql`: llena el directorio de fragmentos después de cargar los datos | #12 | Arturo |
| `pruebas/` | Scripts que comprueban las reglas de la base (`011_asignacion.sql`, `033_seguridad.sql`), cortan y reconectan la réplica (`025_*.sql`) y crean la ruta de hoy para la demostración (`demo_ruta_hoy.sql`) | #11, #33, #25, #27 | Arturo, Jesús |
| `catalogos/` | Colonias de SEPOMEX con su zona y los scripts para regenerarlas | #9 | Tadeo |
| Replicación, roles y respaldos | `replicacion/`: pg_hba.conf, primario.sql y estado.sql (#19); `esquema/009_roles.sql` (#33); `respaldos/`: respaldo diario, restauración y conteos (#39) | #19, #33, #39 | Arturo |

- La explicación de cada parte va en `docs/bd/`.
- Nunca se suben contraseñas: los scripts las leen de variables de entorno (`.env`).
