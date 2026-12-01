-- 013_limpieza.sql
-- Plazos de conservación de los datos del destinatario (#104, docs/seguridad/marco-legal.md).
-- Depende de 001_tablas.sql y 008_cifrado.sql.
--
-- 30 días después de su última visita (entregado o devuelto), el paquete ya no necesita
-- los datos de su destinatario: se quitan el nombre, el teléfono, la dirección y las
-- referencias, y las coordenadas de la entrega se redondean a 2 decimales (unos 1.1 km,
-- del tamaño de una colonia). Se quedan la colonia y la zona del paquete, que es lo que
-- usan los reportes. No se borra el renglón: el paquete y su historial siguen completos.

-- Cuándo se anonimizó. NULL = todavía tiene sus datos.
ALTER TABLE destinatario ADD COLUMN anonimizado_en timestamptz;

-- El trigger de 008 cifra la dirección cada vez que cambia y para eso pide la llave.
-- Un destinatario anonimizado ya no tiene nada que cifrar, así que se salta el cifrado
-- (y la tarea de limpieza no necesita la llave).
CREATE OR REPLACE FUNCTION cifrar_destinatario()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.anonimizado_en IS NOT NULL THEN
        RETURN NEW;
    END IF;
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

-- Anonimiza a los destinatarios cuyo paquete terminó (entregado o devuelto) hace más de
-- p_dias días. Regresa cuántos anonimizó. Se puede correr las veces que sea: los que ya
-- están anonimizados no se vuelven a tocar.
CREATE FUNCTION anonimizar_destinatarios(p_dias integer DEFAULT 30)
RETURNS integer
LANGUAGE plpgsql
AS $$
DECLARE
    v_cuantos integer;
BEGIN
    IF p_dias < 1 THEN
        RAISE EXCEPTION 'Los días deben ser 1 o más' USING ERRCODE = 'ZN010';
    END IF;

    WITH vencidos AS (
        SELECT d.zona_id, d.paquete_id
        FROM destinatario d
        JOIN paquete p USING (zona_id, paquete_id)
        JOIN asignacion a USING (zona_id, paquete_id)
        JOIN entrega e USING (asignacion_id)
        WHERE d.anonimizado_en IS NULL
          AND p.estado IN ('entregado', 'devuelto')
        GROUP BY d.zona_id, d.paquete_id
        HAVING max(e.registrada_en) < now() - make_interval(days => p_dias)
    ),
    coordenadas AS (
        UPDATE entrega e
        SET latitud  = round(e.latitud, 2),
            longitud = round(e.longitud, 2)
        FROM asignacion a
        JOIN vencidos v USING (zona_id, paquete_id)
        WHERE e.asignacion_id = a.asignacion_id
    )
    UPDATE destinatario d
    SET nombre           = 'Anonimizado',
        telefono         = NULL,
        telefono_mascara = NULL,
        calle_numero     = 'Anonimizado',
        referencias      = NULL,
        anonimizado_en   = now()
    FROM vencidos v
    WHERE d.zona_id = v.zona_id AND d.paquete_id = v.paquete_id;

    GET DIAGNOSTICS v_cuantos = ROW_COUNT;
    RETURN v_cuantos;
END;
$$;
