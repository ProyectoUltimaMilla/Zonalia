-- 011_entregas.sql
-- Columnas de la confirmación de entrega (issue #27). Depende de 001_tablas.sql.

-- La app manda una clave única por confirmación. Si la red falla y la reenvía, la base la
-- reconoce y no guarda la entrega dos veces (idempotencia).
ALTER TABLE entrega ADD COLUMN clave_idempotencia uuid UNIQUE;

-- Huella SHA-256 de la foto y su firma Ed25519 (en base64). Si alguien cambia la foto
-- guardada, la huella ya no coincide; si cambia la huella, la firma ya no es válida.
ALTER TABLE entrega ADD COLUMN foto_sha256 char(64);
ALTER TABLE entrega ADD COLUMN firma_ed25519 text;

-- Quién confirmó (el repartidor de la ruta).
ALTER TABLE entrega ADD COLUMN registrada_por bigint REFERENCES usuario (usuario_id);

-- 001_tablas.sql dejó firma_ruta pensando en guardar la firma en un archivo. La firma mide
-- 88 caracteres en base64 y vive en firma_ed25519, junto a la huella, así que se quita.
ALTER TABLE entrega DROP COLUMN firma_ruta;
