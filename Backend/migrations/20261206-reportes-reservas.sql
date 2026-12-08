BEGIN;

CREATE TABLE IF NOT EXISTS schema_migrations (
  nombre varchar(255) PRIMARY KEY,
  aplicada_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE reservas
  ADD COLUMN IF NOT EXISTS fecha_confirmacion timestamptz,
  ADD COLUMN IF NOT EXISTS fecha_cancelacion timestamptz;

CREATE INDEX IF NOT EXISTS ix_reservas_fecha_estado
  ON reservas (fecha, estado);

CREATE INDEX IF NOT EXISTS ix_reservas_usuario_fecha_estado
  ON reservas (id_usuario, fecha, estado);

CREATE INDEX IF NOT EXISTS ix_resenas_restaurante_fecha
  ON resenas (id_restaurante, fecha);

INSERT INTO schema_migrations (nombre)
VALUES ('20261206-reportes-reservas.sql')
ON CONFLICT (nombre) DO NOTHING;

COMMIT;
