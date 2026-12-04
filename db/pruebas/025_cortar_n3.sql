-- 025_cortar_n3.sql
-- Ensayo en una sola laptop de la partición N2-N3 (#25): N3 deja de recibir de N2, pero
-- N1 sigue viendo a N2. Se corre en N3. Lo deshace 025_reconectar_n3.sql.
-- Entre laptops la partición es real: se quitan de la política de Tailscale las reglas N2 <-> N3
-- (infra/vpn/politica-tailscale.hujson).
--
-- Cómo: a la conexión de N3 hacia N2 se le agrega al final un puerto que no existe.
\set QUIET on
SELECT current_setting('primary_conninfo') || ' port=1' AS cortado \gset
ALTER SYSTEM SET primary_conninfo = :'cortado';
SELECT pg_reload_conf();
\echo 'N3 ya no se conecta a N2. Revisa el vigilante: no debe promover.'
