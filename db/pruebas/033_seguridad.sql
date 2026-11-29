-- 033_seguridad.sql
-- Pruebas del issue #33: cuentas separadas, cifrado en reposo y vista enmascarada.
-- Se corre con el administrador sobre la base con los 100 mil paquetes. Todo pasa dentro
-- de una transacción que al final se deshace. Cada prueba imprime "OK n: ...";
-- si algo no se cumple, el script se detiene con "FALLA".
--
-- Uso (desde la raíz del repo, con el .env lleno):
--   docker compose exec -T db sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"' < db/pruebas/033_seguridad.sql

\set QUIET on
\getenv api_usuario POSTGRES_API_USER
\getenv analisis_usuario POSTGRES_ANALISIS_USER
BEGIN;

-- 1. La cuenta de la API no puede borrar tablas ni filas.
SET LOCAL ROLE :"api_usuario";
DO $$
BEGIN
    BEGIN
        DROP TABLE paquete_historial;
        RAISE EXCEPTION 'FALLA 1: la cuenta de la API pudo borrar una tabla';
    EXCEPTION WHEN insufficient_privilege THEN
        NULL;
    END;
    BEGIN
        DELETE FROM usuario WHERE false;
        RAISE EXCEPTION 'FALLA 1: la cuenta de la API puede hacer DELETE';
    EXCEPTION WHEN insufficient_privilege THEN
        NULL;
    END;
    BEGIN
        CREATE TABLE intrusa (x int);
        RAISE EXCEPTION 'FALLA 1: la cuenta de la API pudo crear una tabla';
    EXCEPTION WHEN insufficient_privilege THEN
        NULL;
    END;
    PERFORM count(*) FROM paquete;   -- leer sí puede
    RAISE NOTICE 'OK 1: la API lee datos, pero no borra tablas, no hace DELETE y no crea tablas';
END;
$$;
RESET ROLE;

-- 2. Un SELECT directo muestra el teléfono y la dirección cifrados.
DO $$
DECLARE
    v_cifrados integer;
BEGIN
    SELECT count(*) INTO v_cifrados FROM destinatario
    WHERE telefono LIKE '-----BEGIN PGP MESSAGE-----%'
      AND calle_numero LIKE '-----BEGIN PGP MESSAGE-----%';
    IF v_cifrados <> (SELECT count(*) FROM destinatario) THEN
        RAISE EXCEPTION 'FALLA 2: hay destinatarios sin cifrar';
    END IF;
    RAISE NOTICE 'OK 2: los % destinatarios tienen teléfono y dirección cifrados', v_cifrados;
END;
$$;

-- 3. Sin la llave en la conexión no se puede descifrar.
DO $$
BEGIN
    PERFORM descifrar(telefono) FROM destinatario LIMIT 1;
    RAISE EXCEPTION 'FALLA 3: se descifró sin la llave';
EXCEPTION WHEN SQLSTATE 'ZN007' THEN
    RAISE NOTICE 'OK 3: sin la llave, descifrar() falla con ZN007';
END;
$$;

-- 4. Con una llave de prueba (la real nunca se escribe aquí): el trigger cifra al guardar,
--    deja la máscara y descifrar() regresa el valor original.
DO $$
DECLARE
    v_fila destinatario;
BEGIN
    PERFORM set_config('zonalia.llave_cifrado', 'llave-de-prueba-solo-para-este-script-033', true);
    UPDATE destinatario SET telefono = '4491234567'
    WHERE (zona_id, paquete_id) = (SELECT zona_id, paquete_id FROM destinatario LIMIT 1)
    RETURNING * INTO v_fila;
    IF v_fila.telefono NOT LIKE '-----BEGIN PGP MESSAGE-----%'
       OR v_fila.telefono_mascara <> '******4567'
       OR descifrar(v_fila.telefono) <> '4491234567' THEN
        RAISE EXCEPTION 'FALLA 4: el trigger no cifró o la máscara está mal';
    END IF;
    RAISE NOTICE 'OK 4: el trigger cifra al guardar, deja la máscara % y descifrar() regresa el original',
        v_fila.telefono_mascara;
END;
$$;

-- 5. La cuenta de análisis no ve datos personales; la vista sí muestra el teléfono enmascarado.
SET LOCAL ROLE :"analisis_usuario";
DO $$
DECLARE
    v_vista record;
BEGIN
    BEGIN
        PERFORM 1 FROM destinatario LIMIT 1;
        RAISE EXCEPTION 'FALLA 5: la cuenta de análisis lee destinatario';
    EXCEPTION WHEN insufficient_privilege THEN
        NULL;
    END;
    BEGIN
        PERFORM hash_contrasena FROM usuario LIMIT 1;
        RAISE EXCEPTION 'FALLA 5: la cuenta de análisis lee los hashes de contraseña';
    EXCEPTION WHEN insufficient_privilege THEN
        NULL;
    END;
    BEGIN
        UPDATE paquete SET peso_kg = 1 WHERE false;
        RAISE EXCEPTION 'FALLA 5: la cuenta de análisis puede escribir';
    EXCEPTION WHEN insufficient_privilege THEN
        NULL;
    END;
    SELECT * INTO v_vista FROM destinatario_enmascarado LIMIT 1;
    IF v_vista.telefono !~ '^\*{6}[0-9]{4}$' OR v_vista.seudonimo !~ '^D-[0-9a-f]{12}$' THEN
        RAISE EXCEPTION 'FALLA 5: la vista no enmascara el teléfono o el seudónimo';
    END IF;
    RAISE NOTICE 'OK 5: análisis no lee destinatario ni contraseñas ni escribe; la vista da % y %',
        v_vista.seudonimo, v_vista.telefono;
END;
$$;
RESET ROLE;

ROLLBACK;
\echo 'Pruebas del #33 terminadas: todo OK.'
