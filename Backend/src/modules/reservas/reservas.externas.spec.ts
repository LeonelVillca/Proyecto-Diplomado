import { BadRequestException, ForbiddenException } from '@nestjs/common';
import { Mesa } from '../mesa/mesa.entity';
import { Usuario } from '../usuarios/usuario.entity';
import { ReservasService } from './reservas.service';

describe('Creación de reservas externas', () => {
  beforeEach(() =>
    jest.spyOn(Date, 'now').mockReturnValue(Date.parse('2026-09-25T15:00:00Z')),
  );
  afterEach(() => jest.restoreAllMocks());
  const dto = {
    idMesa: 2,
    fecha: '2026-09-25',
    hora: '13:00',
    numeroPersonas: 2,
    origen: 'whatsapp' as const,
    nombreContacto: '  Ana Rojas  ',
    telefonoContacto: '  71234567  ',
  };

  function preparar(solapadas = 0) {
    const gateway = {
      emitNuevaReserva: jest.fn(),
      emitActualizacionReserva: jest.fn(),
    };
    const usuarios = { findOne: jest.fn() };
    const mesas = {
      update: jest.fn().mockResolvedValue({ affected: 0 }),
      findOne: jest.fn().mockResolvedValue({
        id: 2,
        estado: 'libre',
        capacidad: 4,
        restaurante: { id: 7 },
      }),
    };
    const reservas = {
      create: jest.fn((data) => data),
      save: jest.fn(async (data) => ({ id: 44, ...data })),
      createQueryBuilder: jest.fn(() => ({
        where: jest.fn().mockReturnThis(),
        andWhere: jest.fn().mockReturnThis(),
        getCount: jest.fn().mockResolvedValue(solapadas),
      })),
    };
    const manager = {
      query: jest.fn(async (sql: string) =>
        sql.includes('mesa_bloqueo_horario') ? [] : [{ id_mesa: 2 }],
      ),
      findOne: jest.fn(),
      save: jest.fn(async (_entity, reserva) => reserva),
      getRepository: jest.fn((entity) =>
        entity === Mesa ? mesas : entity === Usuario ? usuarios : reservas,
      ),
    };
    const repo = {
      ...reservas,
      manager: { transaction: jest.fn(async (callback) => callback(manager)) },
    };
    const service = new ReservasService(
      repo as any,
      usuarios as any,
      mesas as any,
      {
        find: jest
          .fn()
          .mockResolvedValue([{ horaInicio: '12:00', horaFin: '16:00' }]),
      } as any,
      { findOne: jest.fn().mockResolvedValue(null) } as any,
      gateway as any,
      {} as any,
    );
    return { service, reservas, usuarios, gateway, manager };
  }

  it('guarda el contacto sin crear un usuario y ocupa la misma tabla de reservas', async () => {
    const { service, reservas, usuarios, gateway } = preparar();
    await expect(service.crearExterna(7, dto)).resolves.toMatchObject({
      id: 44,
      origen: 'whatsapp',
      usuario: null,
      estado: 'pendiente',
      nombreContacto: 'Ana Rojas',
      telefonoContacto: '71234567',
    });
    expect(reservas.save).toHaveBeenCalledTimes(1);
    expect(usuarios.findOne).not.toHaveBeenCalled();
    expect(gateway.emitNuevaReserva).toHaveBeenCalledWith(
      expect.objectContaining({ id: 44, idUsuario: null, idRestaurante: 7 }),
    );
  });

  it('rechaza una solicitud nueva exactamente 30 minutos antes', async () => {
    jest.spyOn(Date, 'now').mockReturnValue(Date.parse('2026-09-25T16:30:00Z'));
    const { service, reservas } = preparar();
    await expect(service.crearExterna(7, dto)).rejects.toThrow(
      'El plazo de confirmación terminó',
    );
    expect(reservas.save).not.toHaveBeenCalled();
  });

  it('rechaza una mesa de otro restaurante', async () => {
    const { service, reservas } = preparar();
    await expect(service.crearExterna(8, dto)).rejects.toBeInstanceOf(
      ForbiddenException,
    );
    expect(reservas.save).not.toHaveBeenCalled();
  });

  it('no guarda una reserva que choca con otra activa', async () => {
    const { service, reservas } = preparar(1);
    await expect(service.crearExterna(7, dto)).rejects.toBeInstanceOf(
      BadRequestException,
    );
    expect(reservas.save).not.toHaveBeenCalled();
  });

  it('exige teléfono para una reserva recibida por WhatsApp', async () => {
    const { service, reservas } = preparar();
    await expect(
      service.crearExterna(7, { ...dto, telefonoContacto: ' ' }),
    ).rejects.toBeInstanceOf(BadRequestException);
    expect(reservas.save).not.toHaveBeenCalled();
  });

  it('cancela una reserva externa activa y avisa al restaurante', async () => {
    const { service, gateway, manager } = preparar();
    const reserva = {
      id: 44,
      estado: 'confirmada',
      usuario: null,
      mesa: { restaurante: { id: 7 } },
    };
    manager.findOne.mockResolvedValue(reserva);
    await service.eliminar(44);
    expect(reserva.estado).toBe('cancelada');
    expect(manager.save).toHaveBeenCalledTimes(1);
    expect(gateway.emitActualizacionReserva).toHaveBeenCalledWith(
      44,
      'cancelada',
      7,
      null,
    );
  });

  it('no convierte una reserva externa finalizada en cancelada', async () => {
    const { service, gateway, manager } = preparar();
    manager.findOne.mockResolvedValue({
      id: 44,
      estado: 'finalizada',
      usuario: null,
      mesa: { restaurante: { id: 7 } },
    });
    await expect(service.eliminar(44)).rejects.toBeInstanceOf(
      BadRequestException,
    );
    expect(manager.save).not.toHaveBeenCalled();
    expect(gateway.emitActualizacionReserva).not.toHaveBeenCalled();
  });
});
