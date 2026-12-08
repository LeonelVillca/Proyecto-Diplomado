import { validarPlazoConfirmacion } from './reserva-confirmacion';
import { ReservasVencimientoService } from './reservas-vencimiento.service';

describe('Plazo de confirmación', () => {
  afterEach(() => jest.restoreAllMocks());

  it.each([
    ['2026-12-04T17:29:59.999Z', false],
    ['2026-12-04T17:30:00.000Z', true],
    ['2026-12-04T17:30:00.001Z', true],
  ])(
    'comprueba el límite de una reserva de las 14:00 en Tarija: %s',
    (ahora, vence) => {
      jest.spyOn(Date, 'now').mockReturnValue(Date.parse(ahora as string));
      const validar = () =>
        validarPlazoConfirmacion('2026-12-04', '14:00', 'America/La_Paz');
      if (vence) expect(validar).toThrow('El plazo de confirmación terminó');
      else expect(validar).not.toThrow();
    },
  );
});

describe('Cancelación automática por falta de confirmación', () => {
  const aviso = {
    id: 12,
    idUsuario: 3,
    idRestaurante: 7,
    idNotificacion: '21',
    titulo: 'Reserva cancelada por falta de confirmación',
    mensaje: 'El restaurante no confirmó tu reserva.',
  };

  function preparar(filas = [aviso]) {
    const query = jest.fn().mockResolvedValue(filas);
    const gateway = {
      emitActualizacionReserva: jest.fn().mockResolvedValue(undefined),
    };
    const notificaciones = {
      enviarPush: jest.fn().mockResolvedValue(undefined),
    };
    const service = new ReservasVencimientoService(
      { query } as any,
      gateway as any,
      notificaciones as any,
    );
    return { query, gateway, notificaciones, service };
  }

  it('persiste la cancelación y el aviso juntos, y comunica el cambio al cliente', async () => {
    const ctx = preparar();
    await expect(ctx.service.cancelarPendientesVencidas()).resolves.toBe(1);
    const [sql, params] = ctx.query.mock.calls[0];
    expect(sql).toContain("r.estado = 'pendiente'");
    expect(sql).toContain("SET estado = 'cancelada'");
    expect(sql).toContain('AT TIME ZONE');
    expect(sql).toContain("- ($2 * INTERVAL '1 minute') <= NOW()");
    expect(sql).toContain('INSERT INTO notificacion');
    expect(sql).toContain('FROM canceladas WHERE id_usuario IS NOT NULL');
    expect(params[1]).toBe(30);
    expect(ctx.gateway.emitActualizacionReserva).toHaveBeenCalledWith(
      12,
      'cancelada',
      7,
      3,
    );
    expect(ctx.notificaciones.enviarPush).toHaveBeenCalledWith(
      expect.objectContaining({
        id: '21',
        tipo: 'reserva_sin_confirmar',
        usuario: { id: 3 },
        reserva: { id: 12 },
      }),
    );
  });

  it('en la siguiente revisión no duplica avisos de reservas ya canceladas', async () => {
    const ctx = preparar();
    await ctx.service.cancelarPendientesVencidas();
    ctx.query.mockResolvedValue([]);
    await expect(ctx.service.cancelarPendientesVencidas()).resolves.toBe(0);
    expect(ctx.notificaciones.enviarPush).toHaveBeenCalledTimes(1);
  });

  it('cancela reservas externas sin intentar avisar a un usuario inexistente', async () => {
    const ctx = preparar([
      { ...aviso, idUsuario: null, idNotificacion: null },
    ] as any);
    await expect(ctx.service.cancelarPendientesVencidas()).resolves.toBe(1);
    expect(ctx.gateway.emitActualizacionReserva).toHaveBeenCalledWith(
      12,
      'cancelada',
      7,
      null,
    );
    expect(ctx.notificaciones.enviarPush).not.toHaveBeenCalled();
  });

  it('si falla la operación atómica, no emite un cambio ni envía push', async () => {
    const ctx = preparar();
    ctx.query.mockRejectedValue(new Error('Error al guardar el aviso'));
    await expect(ctx.service.cancelarPendientesVencidas()).rejects.toThrow(
      'Error al guardar el aviso',
    );
    expect(ctx.gateway.emitActualizacionReserva).not.toHaveBeenCalled();
    expect(ctx.notificaciones.enviarPush).not.toHaveBeenCalled();
  });
});
