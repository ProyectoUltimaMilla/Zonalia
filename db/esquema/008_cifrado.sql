-- 008_cifrado.sql
-- Cifrado en reposo y enmascaramiento de los datos del destinatario (issue #33).
-- Depende de 001_tablas.sql.
--
-- Qué se cifra: el teléfono y la dirección (calle_numero) con pgcrypto (AES-256, formato OpenPGP).
-- Dónde está la llave: NO en la base. Cada conexión que escribe o lee esos datos la manda en
-- la variable de sesión zonalia.llave_cifrado (la API y el generador la toman de
-- LLAVE_CIFRADO_DESTINATARIO del .env). Un respaldo o una copia de la base no trae la llave.

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Llave de la conexión actual. Sin llave no se puede cifrar ni descifrar (ZN007).
CREATE FUNCTION llave_destinatario()
RETURNS text
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_llave text := current_setting('zonalia.llave_cifrado', true);
BEGIN
    IF v_llave IS NULL OR length(v_llave) < 32 THEN
        RAISE EXCEPTION 'La conexión no trae la llave de cifrado del destinatario'
            USING ERRCODE = 'ZN007';
    END IF;
    RETURN v_llave;
END;
$$;

CREATE FUNCTION cifrar(p_texto text)
RETURNS text
LANGUAGE sql
VOLATILE
AS $$
    SELECT armor(pgp_sym_encrypt(p_texto, llave_destinatario(), 'cipher-algo=aes256'));
$$;

CREATE FUNCTION descifrar(p_cifrado text)
RETURNS text
LANGUAGE sql
STABLE
AS $$
    SELECT pgp_sym_decrypt(dearmor(p_cifrado), llave_destinatario());
$$;

-- Últimos 4 dígitos visibles; se calcula al guardar, antes de cifrar.
ALTER TABLE destinatario ADD COLUMN telefono_mascara text;

-- Cifra al guardar. Si el valor ya viene cifrado (empieza con el encabezado de OpenPGP), lo deja.
CREATE FUNCTION cifrar_destinatario()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.telefono IS NOT NULL AND NEW.telefono NOT LIKE '-----BEGIN PGP MESSAGE-----%' THEN
        NEW.telefono_mascara := repeat('*', greatest(length(NEW.telefono) - 4, 0))
                                || right(NEW.telefono, 4);
        NEW.telefono := cifrar(NEW.telefono);
    END IF;
    IF NEW.calle_numero NOT LIKE '-----BEGIN PGP MESSAGE-----%' THEN
        NEW.calle_numero := cifrar(NEW.calle_numero);
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER destinatario_cifrar
    BEFORE INSERT OR UPDATE OF telefono, calle_numero ON destinatario
    FOR EACH ROW EXECUTE FUNCTION cifrar_destinatario();

-- Vista para análisis y reportes: nunca muestra el nombre, el teléfono ni la dirección.
-- El seudónimo es un hash: el mismo destinatario del mismo paquete da siempre el mismo,
-- pero no se puede regresar al nombre.
CREATE VIEW destinatario_enmascarado AS
SELECT d.zona_id,
       d.paquete_id,
       'D-' || left(encode(digest(d.nombre || ':' || d.paquete_id::text, 'sha256'), 'hex'), 12)
           AS seudonimo,
       d.telefono_mascara AS telefono,
       p.colonia_id
FROM destinatario d
JOIN paquete p ON p.zona_id = d.zona_id AND p.paquete_id = d.paquete_id;
