-- conteos.sql (#39): filas por tabla, en el mismo orden en las dos bases.
-- Las particiones del #12 se cuentan una por una para comprobar que cada paquete
-- regresó a la partición de su zona.
SELECT 'zona', count(*) FROM zona
UNION ALL SELECT 'colonia', count(*) FROM colonia
UNION ALL SELECT 'paqueteria', count(*) FROM paqueteria
UNION ALL SELECT 'usuario', count(*) FROM usuario
UNION ALL SELECT 'repartidor', count(*) FROM repartidor
UNION ALL SELECT 'manifiesto', count(*) FROM manifiesto
UNION ALL SELECT 'paquete', count(*) FROM paquete
UNION ALL SELECT 'paquete_z1_centro', count(*) FROM paquete_z1_centro
UNION ALL SELECT 'paquete_z2_norte', count(*) FROM paquete_z2_norte
UNION ALL SELECT 'paquete_z3_oriente', count(*) FROM paquete_z3_oriente
UNION ALL SELECT 'paquete_z4_sur', count(*) FROM paquete_z4_sur
UNION ALL SELECT 'paquete_z5_poniente', count(*) FROM paquete_z5_poniente
UNION ALL SELECT 'paquete_sin_zona', count(*) FROM paquete_sin_zona
UNION ALL SELECT 'destinatario', count(*) FROM destinatario
UNION ALL SELECT 'ruta', count(*) FROM ruta
UNION ALL SELECT 'asignacion', count(*) FROM asignacion
UNION ALL SELECT 'entrega', count(*) FROM entrega
UNION ALL SELECT 'paquete_historial', count(*) FROM paquete_historial
UNION ALL SELECT 'directorio_fragmentos', count(*) FROM directorio_fragmentos
ORDER BY 1;
