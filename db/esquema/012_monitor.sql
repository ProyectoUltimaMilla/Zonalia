-- 012_monitor.sql
-- Cuenta del monitoreo de nodos (issue #32). Depende de 009.
-- Solo puede conectarse y leer las vistas de estadísticas (pg_monitor): cuántas conexiones
-- hay, cuánto mide la base y cuánto va atrás la réplica. No lee paquetes, destinatarios
-- ni usuarios, y no puede escribir nada. El nombre y la contraseña salen del .env.

\getenv base POSTGRES_DB
\getenv usuario MONITOR_USER
\getenv clave MONITOR_PASSWORD

SELECT format('CREATE ROLE %I LOGIN PASSWORD %L', :'usuario', :'clave')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = :'usuario')
\gexec

GRANT CONNECT ON DATABASE :"base" TO :"usuario";
GRANT pg_monitor TO :"usuario";
