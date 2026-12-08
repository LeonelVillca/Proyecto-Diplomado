BEGIN;

CREATE TABLE IF NOT EXISTS schema_migrations (
  nombre varchar(255) PRIMARY KEY,
  aplicada_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE reservas ADD COLUMN IF NOT EXISTS motivo_cancelacion varchar(255);

ALTER TABLE notificacion DROP CONSTRAINT IF EXISTS notificacion_tipo_check;
ALTER TABLE notificacion ADD CONSTRAINT notificacion_tipo_check
  CHECK (tipo IN ('reserva_confirmada', 'reserva_rechazada', 'reserva_sin_confirmar'));

INSERT INTO schema_migrations (nombre)
VALUES ('20261204-reservas-vencimiento.sql')
ON CONFLICT (nombre) DO NOTHING;

COMMIT;
