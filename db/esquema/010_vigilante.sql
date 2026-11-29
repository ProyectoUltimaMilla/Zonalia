-- 010_vigilante.sql
-- Cuenta del vigilante de la base (issue #25, ADR-004). Depende de 007 y 009.
-- El vigilante corre en N1 y solo puede: ver el estado de la replicación, promover una réplica,
-- poner una base en solo lectura y actualizar el directorio de fragmentos. No lee ni cambia
-- paquetes ni usuarios. El nombre y la contraseña salen del .env.

\getenv base POSTGRES_DB
\getenv usuario VIGILANTE_USER
\getenv clave VIGILANTE_PASSWORD

SELECT format('CREATE ROLE %I LOGIN PASSWORD %L', :'usuario', :'clave')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = :'usuario')
\gexec

GRANT CONNECT ON DATABASE :"base" TO :"usuario";
GRANT pg_monitor TO :"usuario";                                   -- ver pg_stat_wal_receiver
GRANT EXECUTE ON FUNCTION pg_promote(boolean, integer) TO :"usuario";
GRANT EXECUTE ON FUNCTION pg_reload_conf() TO :"usuario";
GRANT ALTER SYSTEM ON PARAMETER default_transaction_read_only TO :"usuario";
GRANT USAGE ON SCHEMA public TO :"usuario";
GRANT SELECT, UPDATE (nodo_primario, nodo_replica, actualizado_en) ON directorio_fragmentos TO :"usuario";
