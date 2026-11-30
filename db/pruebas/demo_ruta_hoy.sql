-- Ruta de demostración para HOY (#27 y #35). Los 100 000 paquetes del generador tienen
-- fechas pasadas, así que nadie tiene ruta hoy. Este script toma 12 paquetes "recibido"
-- de la zona de rep01 y se los asigna con la fecha de hoy en Aguascalientes. Usa el mismo
-- procedimiento que la API (asignar_paquete, #11): respeta capacidad, estados e historial.
-- Correr con:
--   docker compose exec -T db sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"' < db/pruebas/demo_ruta_hoy.sql
DO $$
DECLARE
    v_rep    bigint;
    v_zona   smallint;
    v_admin  bigint;
    v_hoy    date := (now() AT TIME ZONE 'America/Mexico_City')::date;
    v_p      record;
    v_total  integer := 0;
BEGIN
    SELECT u.usuario_id, r.zona_id INTO v_rep, v_zona
      FROM usuario u JOIN repartidor r ON r.usuario_id = u.usuario_id
     WHERE u.nombre_usuario = 'rep01';
    IF v_rep IS NULL THEN
        RAISE EXCEPTION 'No existe rep01: primero corre el generador con --cargar';
    END IF;
    SELECT usuario_id INTO v_admin FROM usuario WHERE rol = 'admin' ORDER BY usuario_id LIMIT 1;
    PERFORM set_config('zonalia.usuario_id', v_admin::text, true);

    FOR v_p IN
        SELECT zona_id, paquete_id FROM paquete
         WHERE zona_id = v_zona AND estado = 'recibido'
         ORDER BY paquete_id LIMIT 12
    LOOP
        CALL asignar_paquete(v_p.zona_id, v_p.paquete_id, v_rep, v_admin, v_hoy);
        v_total := v_total + 1;
    END LOOP;
    RAISE NOTICE 'rep01 tiene % paquetes para hoy (%)', v_total, v_hoy;
END
$$;
