BEGIN;

CREATE TABLE IF NOT EXISTS schema_migrations (
  nombre varchar(255) PRIMARY KEY,
  aplicada_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE reservas
  ADD COLUMN IF NOT EXISTS fecha_llegada timestamptz;

ALTER TABLE reservas DROP CONSTRAINT IF EXISTS ck_reserva_estado;
ALTER TABLE reservas ADD CONSTRAINT ck_reserva_estado
  CHECK (estado IN (
    'pendiente', 'confirmada', 'rechazada', 'finalizada', 'cancelada', 'no_asistio'
  ));

INSERT INTO schema_migrations (nombre)
VALUES ('20261206-reservas-asistencia.sql')
ON CONFLICT (nombre) DO NOTHING;

COMMIT;
