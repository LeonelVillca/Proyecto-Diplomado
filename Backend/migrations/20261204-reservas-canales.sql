BEGIN;

CREATE TABLE IF NOT EXISTS schema_migrations (
  nombre varchar(255) PRIMARY KEY,
  aplicada_at timestamptz NOT NULL DEFAULT now()
);

-- Las reservas existentes proceden de la aplicacion movil.
-- El valor por defecto mantiene compatible la creacion digital actual.
ALTER TABLE reservas
  ADD COLUMN origen varchar(20),
  ADD COLUMN nombre_contacto varchar(150),
  ADD COLUMN telefono_contacto varchar(30);

UPDATE reservas
SET origen = 'app';

ALTER TABLE reservas
  ALTER COLUMN origen SET DEFAULT 'app',
  ALTER COLUMN origen SET NOT NULL,
  ALTER COLUMN id_usuario DROP NOT NULL;

-- La app siempre identifica al cliente por su cuenta. Las reservas externas
-- no requieren una cuenta; guardan nombre y, salvo las presenciales, telefono.
ALTER TABLE reservas
  ADD CONSTRAINT ck_reserva_origen_contacto CHECK (
    (origen = 'app' AND id_usuario IS NOT NULL)
    OR (
      origen IN ('telefono', 'whatsapp', 'presencial')
      AND id_usuario IS NULL
      AND NULLIF(BTRIM(nombre_contacto), '') IS NOT NULL
      AND (
        origen = 'presencial'
        OR NULLIF(BTRIM(telefono_contacto), '') IS NOT NULL
      )
    )
  );

INSERT INTO schema_migrations (nombre)
VALUES ('20261204-reservas-canales.sql')
ON CONFLICT (nombre) DO NOTHING;

COMMIT;
