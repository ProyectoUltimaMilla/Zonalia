-- 025_reconectar_n3.sql
-- Deshace 025_cortar_n3.sql (#25): N3 vuelve a recibir de N2. Se corre en N3.
\set QUIET on
SELECT regexp_replace(current_setting('primary_conninfo'), ' port=1$', '') AS sano \gset
ALTER SYSTEM SET primary_conninfo = :'sano';
SELECT pg_reload_conf();
\echo 'N3 se vuelve a conectar a N2 en unos segundos.'
