-- 009_roles.sql
-- Cuentas separadas de la base (issue #33). Depende de 001 a 008.
-- PostgreSQL lo corre solo la primera vez que arranca, con el usuario administrador
-- (POSTGRES_ADMIN_USER), que es el dueño de todas las tablas.
--
--   administrador  dueño de todo: crea, cambia y borra tablas. Solo para mantenimiento.
--   api            lee y escribe datos, pero no puede borrar filas ni crear, cambiar o borrar tablas.
--   analisis       solo lectura y sin datos personales: no ve destinatario, solo la vista enmascarada.
--
-- Los nombres y contraseñas salen del .env (compose se los pasa al contenedor), nunca del repo.

\getenv base POSTGRES_DB
\getenv api_usuario POSTGRES_API_USER
\getenv api_clave POSTGRES_API_PASSWORD
\getenv analisis_usuario POSTGRES_ANALISIS_USER
\getenv analisis_clave POSTGRES_ANALISIS_PASSWORD

SELECT format('CREATE ROLE %I LOGIN PASSWORD %L', :'api_usuario', :'api_clave')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = :'api_usuario')
\gexec
SELECT format('CREATE ROLE %I LOGIN PASSWORD %L', :'analisis_usuario', :'analisis_clave')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = :'analisis_usuario')
\gexec

-- Nadie más que el administrador puede crear objetos.
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON DATABASE :"base" FROM PUBLIC;

-- API: datos sí, estructura no. Sin DELETE: los usuarios se desactivan (#28) y los paquetes
-- cambian de estado; no se borran.
GRANT CONNECT ON DATABASE :"base" TO :"api_usuario";
GRANT USAGE ON SCHEMA public TO :"api_usuario";
GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA public TO :"api_usuario";
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO :"api_usuario";
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT, INSERT, UPDATE ON TABLES TO :"api_usuario";
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT USAGE, SELECT ON SEQUENCES TO :"api_usuario";

-- Análisis: solo lectura, sin la tabla de datos personales ni las contraseñas.
GRANT CONNECT ON DATABASE :"base" TO :"analisis_usuario";
GRANT USAGE ON SCHEMA public TO :"analisis_usuario";
GRANT SELECT ON ALL TABLES IN SCHEMA public TO :"analisis_usuario";
REVOKE SELECT ON destinatario FROM :"analisis_usuario";
REVOKE SELECT ON usuario FROM :"analisis_usuario";
GRANT SELECT (usuario_id, nombre_usuario, rol, activo) ON usuario TO :"analisis_usuario";
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO :"analisis_usuario";
