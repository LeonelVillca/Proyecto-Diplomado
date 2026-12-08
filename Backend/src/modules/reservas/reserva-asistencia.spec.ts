import {
  estaDentroDeVentanaLlegada,
  limiteLlegadaReserva,
} from './reserva-asistencia';
import { ReservasService } from './reservas.service';

afterEach(() => jest.restoreAllMocks());

describe('Tolerancia de llegada', () => {
  const fecha = '2026-11-20';
  const hora = '16:00';
  const zona = 'America/La_Paz';

  it('calcula el límite quince minutos después de la hora local reservada', () => {
    expect(limiteLlegadaReserva(fecha, hora, zona)).toBe(
      Date.parse('2026-11-20T20:15:00Z'),
    );
  });

  it('acepta la llegada desde quince minutos antes hasta quince después', () => {
    expect(
      estaDentroDeVentanaLlegada(
        fecha,
        hora,
        zona,
        Date.parse('2026-11-20T19:45:00Z'),
      ),
    ).toBe(true);
    expect(
      estaDentroDeVentanaLlegada(
        fecha,
        hora,
        zona,
        Date.parse('2026-11-20T20:15:00Z'),
      ),
    ).toBe(true);
    expect(
      estaDentroDeVentanaLlegada(
        fecha,
        hora,
        zona,
        Date.parse('2026-11-20T19:44:59Z'),
      ),
    ).toBe(false);
    expect(
      estaDentroDeVentanaLlegada(
        fecha,
        hora,
        zona,
        Date.parse('2026-11-20T20:15:01Z'),
      ),
    ).toBe(false);
  });

  it('permite marcar inasistencia solo después de la tolerancia', async () => {
    const ctx = prepararServicio();
    jest.spyOn(Date, 'now').mockReturnValue(Date.parse('2026-11-20T20:15:00Z'));
    await expect(ctx.service.marcarInasistencia(12)).rejects.toThrow(
      'después de los 15 minutos',
    );
    expect(ctx.manager.save).not.toHaveBeenCalled();

    jest.spyOn(Date, 'now').mockReturnValue(Date.parse('2026-11-20T20:15:01Z'));
    await expect(ctx.service.marcarInasistencia(12)).resolves.toMatchObject({
      estado: 'no_asistio',
    });
    expect(ctx.gateway.emitActualizacionReserva).toHaveBeenCalledWith(
      12,
      'no_asistio',
      7,
      3,
    );
  });

  it('permite registrar llegada cinco minutos antes y rechaza fuera de la ventana', async () => {
    const ctx = prepararServicio();
    jest.spyOn(Date, 'now').mockReturnValue(Date.parse('2026-11-20T19:55:00Z'));
    await expect(ctx.service.registrarLlegada(12)).resolves.toMatchObject({
      fechaLlegada: new Date('2026-11-20T19:55:00Z'),
    });

    const tarde = prepararServicio();
    jest.spyOn(Date, 'now').mockReturnValue(Date.parse('2026-11-20T20:15:01Z'));
    await expect(tarde.service.registrarLlegada(12)).rejects.toThrow(
      '15 minutos antes y hasta 15 minutos después',
    );
    expect(tarde.manager.save).not.toHaveBeenCalled();
  });

  it('no permite registrar la llegada más de quince minutos antes', async () => {
    const ctx = prepararServicio();
    jest.spyOn(Date, 'now').mockReturnValue(Date.parse('2026-11-20T19:44:59Z'));
    await expect(ctx.service.registrarLlegada(12)).rejects.toThrow(
      '15 minutos antes y hasta 15 minutos después',
    );
    expect(ctx.manager.save).not.toHaveBeenCalled();
  });
});

function prepararServicio() {
  const reserva = {
    id: 12,
    estado: 'confirmada',
    fecha: '2026-11-20',
    hora: '16:00',
    fechaLlegada: null as Date | null,
    usuario: { id: 3 },
    mesa: { id: 5, restaurante: { id: 7, zonaHoraria: 'America/La_Paz' } },
  };
  const manager = {
    query: jest.fn().mockResolvedValue([]),
    findOne: jest.fn().mockResolvedValue(reserva),
    save: jest.fn(async (_entity, value) => value),
  };
  const repo = {
    manager: { transaction: jest.fn(async (callback) => callback(manager)) },
  };
  const gateway = { emitActualizacionReserva: jest.fn() };
  const notificaciones = {
    crearPorInasistencia: jest.fn().mockResolvedValue({ id: '21' }),
    enviarPush: jest.fn(),
  };
  const service = new ReservasService(
    repo as any,
    {} as any,
    {} as any,
    {} as any,
    {} as any,
    gateway as any,
    notificaciones as any,
  );
  return { service, manager, gateway, notificaciones };
}
