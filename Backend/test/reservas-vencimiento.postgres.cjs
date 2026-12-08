// Verifica SQL y migración en tablas temporales del clúster local dedicado E3.
// No carga .env ni utiliza las bases de datos de desarrollo o producción.
require('reflect-metadata');
const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { resolve } = require('node:path');
const { Client } = require('pg');
const { ReservasVencimientoService } = require('../dist/src/modules/reservas/reservas-vencimiento.service');

async function main() {
  const client = new Client({ host: '127.0.0.1', port: 55433, user: 'mesa_test', database: 'postgres', connectionTimeoutMillis: 3000 });
  await client.connect();
  try {
    const result = await client.query('SHOW data_directory');
    const normalizar = (path) => resolve(path).replaceAll('\\', '/').toLowerCase();
    assert.equal(normalizar(result.rows[0].data_directory), normalizar(resolve(__dirname, '../.test-postgres-runtime')));
    await client.query(`
      SET search_path TO pg_temp;
      CREATE TEMP TABLE schema_migrations (nombre varchar(255) PRIMARY KEY, aplicada_at timestamptz DEFAULT now());
      CREATE TEMP TABLE restaurante (id_restaurante integer PRIMARY KEY, nombre text, zona_horaria text);
      CREATE TEMP TABLE mesa (id_mesa integer PRIMARY KEY, id_restaurante integer);
      CREATE TEMP TABLE reservas (id_reserva integer PRIMARY KEY, id_usuario integer,
        id_mesa integer, fecha date, hora time, estado varchar(20), actualizado_at timestamptz);
      CREATE TEMP TABLE notificacion (id_notificacion bigserial PRIMARY KEY, id_usuario integer,
        id_reserva integer, tipo varchar(30) CHECK (tipo IN ('reserva_confirmada', 'reserva_rechazada')),
        titulo varchar(120), mensaje text, creada_at timestamptz DEFAULT now(), leida_at timestamptz);
    `);
    // La migración solo puede resolver las tablas temporales de esta conexión.
    await client.query(readFileSync(resolve(__dirname, '../migrations/20261204-reservas-vencimiento.sql'), 'utf8'));
    await client.query(`
      INSERT INTO restaurante VALUES (1, 'Prueba Tarija', 'America/La_Paz'), (2, 'Prueba Tokio', 'Asia/Tokyo');
      INSERT INTO mesa VALUES (1, 1), (2, 2);
      INSERT INTO reservas (id_reserva, id_usuario, id_mesa, fecha, hora, estado)
      SELECT id, usuario, mesa, ((NOW() AT TIME ZONE zona) + diferencia)::date,
        ((NOW() AT TIME ZONE zona) + diferencia)::time, estado
      FROM (VALUES
        (1, 10, 1, 'America/La_Paz', INTERVAL '29 minutes', 'pendiente'),
        (2, 10, 1, 'America/La_Paz', INTERVAL '31 minutes', 'pendiente'),
        (3, 10, 1, 'America/La_Paz', INTERVAL '29 minutes', 'confirmada'),
        (4, 10, 1, 'America/La_Paz', INTERVAL '29 minutes', 'cancelada'),
        (5, NULL::integer, 1, 'America/La_Paz', INTERVAL '29 minutes', 'pendiente'),
        (6, 11, 2, 'Asia/Tokyo', INTERVAL '29 minutes', 'pendiente')
      ) AS datos(id, usuario, mesa, zona, diferencia, estado);
    `);
    const eventos = [], avisos = [];
    const service = new ReservasVencimientoService(
      { query: async (sql, params) => (await client.query(sql, params)).rows },
      { emitActualizacionReserva: async (...args) => { eventos.push(args); } },
      { enviarPush: async (aviso) => { avisos.push(aviso); } },
    );
    assert.equal(await service.cancelarPendientesVencidas(), 3);
    assert.equal(eventos.length, 3);
    assert.equal(avisos.length, 2);
    assert.match(avisos[0].mensaje, /no la confirmó/);
    let filas = (await client.query('SELECT id_reserva, estado, motivo_cancelacion FROM reservas ORDER BY id_reserva')).rows;
    assert.deepEqual(filas.map((r) => r.estado), ['cancelada', 'pendiente', 'confirmada', 'cancelada', 'cancelada', 'cancelada']);
    assert.match(filas[0].motivo_cancelacion, /falta de confirmación/);
    assert.equal(await service.cancelarPendientesVencidas(), 0);
    assert.equal((await client.query('SELECT COUNT(*)::int AS total FROM notificacion')).rows[0].total, 2);
    // Un fallo al crear el aviso debe revertir la cancelación completa.
    await client.query(`ALTER TABLE notificacion ADD CONSTRAINT fallo_aviso CHECK (id_reserva <> 7);
      INSERT INTO reservas SELECT 7, 10, 1, fecha, hora, 'pendiente', NULL, NULL FROM reservas WHERE id_reserva = 1;`);
    await assert.rejects(() => service.cancelarPendientesVencidas());
    filas = (await client.query('SELECT estado FROM reservas WHERE id_reserva = 7')).rows;
    assert.equal(filas[0].estado, 'pendiente');
    console.log('SQL y migración verificados: plazo, zonas horarias, exclusión de confirmadas, reservas externas, idempotencia y reversión ante fallo de notificación.');
  } finally {
    await client.end();
  }
}
main().catch((error) => { console.error(error); process.exitCode = 1; });
