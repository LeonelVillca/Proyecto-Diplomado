import {
  Injectable,
  NotFoundException,
  BadRequestException,
  ForbiddenException,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { In, MoreThanOrEqual, Repository, SelectQueryBuilder } from 'typeorm';
import { Reserva } from './reserva.entity';
import { CrearReservaDto } from './dto/crear-reserva.dto';
import { CrearReservaExternaDto } from './dto/crear-reserva-externa.dto';
import { ActualizarReservaDto } from './dto/actualizar-reserva.dto';
import { ConsultarDisponibilidadDto } from './dto/consultar-disponibilidad.dto';
import { Usuario } from '../usuarios/usuario.entity';
import { Mesa } from '../mesa/mesa.entity';
import { ReservasGateway } from './reservas.gateway';
import { HorarioAtencion } from '../horario-atencion/horario-atencion.entity';
import { ExcepcionHorario } from '../horario-atencion/excepcion-horario.entity';
import { NotificacionesService } from '../notificaciones/notificaciones.service';
import { validarPlazoConfirmacion } from './reserva-confirmacion';
import {
  estaDentroDeVentanaLlegada,
  limiteLlegadaReserva,
  TOLERANCIA_LLEGADA_MINUTOS,
} from './reserva-asistencia';
import {
  bloqueosManualesEnHorario,
  DURACION_ESTADO_MESA_MINUTOS,
  estadoMesaEnHorario,
  instanteEnZonaHoraria,
  liberarEstadosMesaVencidos,
  MARGEN_PREVIO_RESERVA_MINUTOS,
} from '../mesa/mesa-estado';

type DatosCrearReserva = Pick<
  CrearReservaDto,
  'idMesa' | 'fecha' | 'hora' | 'numeroPersonas' | 'comentarios'
> & {
  idUsuario: number | null;
  origen: Reserva['origen'];
  nombreContacto: string | null;
  telefonoContacto: string | null;
};

@Injectable()
export class ReservasService {
  // Recibe los servicios y repositorios que necesita esta clase.
  constructor(
    @InjectRepository(Reserva)
    private readonly reservasRepo: Repository<Reserva>,
    @InjectRepository(Usuario)
    private readonly usuariosRepo: Repository<Usuario>,
    @InjectRepository(Mesa)
    private readonly mesasRepo: Repository<Mesa>,
    @InjectRepository(HorarioAtencion)
    private readonly horariosRepo: Repository<HorarioAtencion>,
    @InjectRepository(ExcepcionHorario)
    private readonly excepcionesRepo: Repository<ExcepcionHorario>,
    private readonly reservasGateway: ReservasGateway,
    private readonly notificaciones: NotificacionesService,
  ) {}

  // Crea una reserva.
  async crear(dto: CrearReservaDto): Promise<Reserva> {
    return this.guardarReserva({
      idUsuario: dto.idUsuario,
      idMesa: dto.idMesa,
      fecha: dto.fecha,
      hora: dto.hora,
      numeroPersonas: dto.numeroPersonas,
      comentarios: dto.comentarios,
      origen: 'app',
      nombreContacto: null,
      telefonoContacto: null,
    });
  }

  // Crea una reserva externa pendiente para una mesa del restaurante.
  async crearExterna(
    idRestaurante: number,
    dto: CrearReservaExternaDto,
  ): Promise<Reserva> {
    const nombreContacto = dto.nombreContacto?.trim();
    const telefonoContacto = dto.telefonoContacto?.trim() || null;
    if (!nombreContacto) {
      throw new BadRequestException('Indica el nombre del cliente');
    }
    if (dto.origen !== 'presencial' && !telefonoContacto) {
      throw new BadRequestException(
        'Indica el teléfono del cliente para este canal',
      );
    }
    return this.guardarReserva(
      {
        idUsuario: null,
        idMesa: dto.idMesa,
        fecha: dto.fecha,
        hora: dto.hora,
        numeroPersonas: dto.numeroPersonas,
        comentarios: dto.comentarios,
        origen: dto.origen,
        nombreContacto,
        telefonoContacto,
      },
      idRestaurante,
    );
  }

  // Aplica las mismas reglas de mesa, horario y solapamiento a ambos canales.
  private async guardarReserva(
    datos: DatosCrearReserva,
    idRestaurante?: number,
  ): Promise<Reserva> {
    let resultado: { guardada: Reserva; mesa: Mesa };
    try {
      resultado = await this.reservasRepo.manager.transaction(
        async (manager) => {
          const mesasRepo = manager.getRepository(Mesa);
          const reservasRepo = manager.getRepository(Reserva);
          const usuariosRepo = manager.getRepository(Usuario);
          // Bloquear la fila base sin relaciones: PostgreSQL no admite FOR
          // UPDATE sobre el lado nullable del LEFT JOIN que crea TypeORM.
          await manager.query(
            'SELECT id_mesa FROM mesa WHERE id_mesa = $1 FOR UPDATE',
            [datos.idMesa],
          );
          await liberarEstadosMesaVencidos(mesasRepo, datos.idMesa);
          const mesa = await mesasRepo.findOne({
            where: { id: datos.idMesa },
            relations: { restaurante: true },
          });
          if (!mesa) throw new NotFoundException('Mesa no encontrada');
          if (
            idRestaurante !== undefined &&
            mesa.restaurante.id !== idRestaurante
          ) {
            throw new ForbiddenException(
              'La mesa no pertenece al restaurante indicado',
            );
          }
          this.validarCapacidadYEstadoMesa(
            {
              ...mesa,
              estado: estadoMesaEnHorario(
                mesa,
                datos.fecha,
                datos.hora,
                DURACION_ESTADO_MESA_MINUTOS,
              ),
            },
            datos.numeroPersonas,
          );
          if (
            (
              await bloqueosManualesEnHorario(
                [datos.idMesa],
                datos.fecha,
                datos.hora,
                DURACION_ESTADO_MESA_MINUTOS,
                (sql, params) => manager.query(sql, params),
              )
            ).length
          ) {
            throw new BadRequestException(
              'La mesa está bloqueada manualmente en ese horario',
            );
          }

          const usuario =
            datos.idUsuario === null
              ? null
              : await usuariosRepo.findOne({ where: { id: datos.idUsuario } });
          if (datos.idUsuario !== null && !usuario) {
            throw new NotFoundException('Usuario no encontrado');
          }

          const duracionMinutos = DURACION_ESTADO_MESA_MINUTOS;
          await this.validarHorarioRestaurante(
            mesa.restaurante.id,
            datos.fecha,
            datos.hora,
            duracionMinutos,
          );
          if (
            await this.haySolapamiento(
              datos.idMesa,
              datos.fecha,
              datos.hora,
              duracionMinutos,
              undefined,
              reservasRepo,
            )
          ) {
            throw new BadRequestException(
              'La mesa no está disponible en la fecha y hora seleccionadas',
            );
          }

          const reserva = reservasRepo.create({
            fecha: datos.fecha,
            hora: datos.hora,
            numeroPersonas: datos.numeroPersonas,
            comentarios: datos.comentarios ?? null,
            origen: datos.origen,
            nombreContacto: datos.nombreContacto,
            telefonoContacto: datos.telefonoContacto,
            usuario,
            mesa,
            estado: 'pendiente',
            duracionMinutos,
          });
          validarPlazoConfirmacion(
            datos.fecha,
            datos.hora,
            mesa.restaurante.zonaHoraria || 'America/La_Paz',
          );
          return { guardada: await reservasRepo.save(reserva), mesa };
        },
      );
    } catch (error) {
      if (this.isSlotConflict(error)) {
        throw new BadRequestException(
          'La mesa no está disponible en la fecha y hora seleccionadas',
        );
      }
      throw error;
    }
    const { guardada, mesa } = resultado;

    // Emitir únicamente los datos necesarios para actualizar las interfaces.
    // No se expone la entidad completa (usuario, correo u otras relaciones).
    const payload = {
      id: guardada.id,
      idUsuario: datos.idUsuario,
      idMesa: datos.idMesa,
      idRestaurante: mesa.restaurante.id,
      fecha: guardada.fecha,
      hora: guardada.hora,
      duracionMinutos: guardada.duracionMinutos,
      numeroPersonas: guardada.numeroPersonas,
      estado: guardada.estado,
    };
    // El evento en tiempo real no debe bloquear la respuesta HTTP.
    void this.reservasGateway.emitNuevaReserva(payload);

    return guardada;
  }

  // Consulta las mesas disponibles para un horario.
  async consultarDisponibilidad(dto: ConsultarDisponibilidadDto): Promise<{
    mesas: Array<{ idMesa: number; numeroMesa: string; capacidad: number }>;
  }> {
    await liberarEstadosMesaVencidos(this.mesasRepo);
    await this.validarHorarioRestaurante(
      dto.idRestaurante,
      dto.fecha,
      dto.hora,
      dto.duracionMinutos,
    );

    const mesas = await this.mesasRepo.find({
      where: {
        restaurante: { id: dto.idRestaurante },
        estado: In(['libre', 'ocupada', 'reservada']),
        capacidad: MoreThanOrEqual(dto.numeroPersonas),
      },
      relations: { restaurante: true },
      order: { capacidad: 'ASC', id: 'ASC' },
    });
    const mesasDisponiblesPorEstado = mesas.filter(
      (mesa) =>
        estadoMesaEnHorario(mesa, dto.fecha, dto.hora, dto.duracionMinutos) ===
        'libre',
    );
    if (mesasDisponiblesPorEstado.length === 0) return { mesas: [] };

    const bloqueos = await bloqueosManualesEnHorario(
      mesasDisponiblesPorEstado.map((mesa) => mesa.id),
      dto.fecha,
      dto.hora,
      dto.duracionMinutos,
      (sql, params) => this.mesasRepo.query(sql, params),
    );
    const idsBloqueadas = new Set(bloqueos.map((bloqueo) => bloqueo.id_mesa));

    const ocupadas = await this.consultaSolapamientos(
      dto.fecha,
      dto.hora,
      dto.duracionMinutos,
    )
      .select('reserva.id_mesa', 'idMesa')
      .andWhere('reserva.id_mesa IN (:...ids)', {
        ids: mesasDisponiblesPorEstado.map((mesa) => mesa.id),
      })
      .getRawMany<{ idMesa: number }>();
    const idsOcupadas = new Set(
      ocupadas.map((reserva) => Number(reserva.idMesa)),
    );

    return {
      mesas: mesasDisponiblesPorEstado
        .filter(
          (mesa) => !idsOcupadas.has(mesa.id) && !idsBloqueadas.has(mesa.id),
        )
        .map((mesa) => ({
          idMesa: mesa.id,
          numeroMesa: mesa.numeroMesa,
          capacidad: mesa.capacidad!,
        })),
    };
  }

  // Consulta la ocupación de un restaurante.
  async consultarOcupacionRestaurante(
    idRestaurante: number,
    fecha: string,
    hora: string,
    duracionMinutos = DURACION_ESTADO_MESA_MINUTOS,
  ): Promise<{
    fecha: string;
    hora: string;
    duracionMinutos: number;
    mesas: Array<{
      idMesa: number;
      numeroMesa: string;
      capacidad: number;
      estado: Mesa['estado'];
      disponible: boolean;
      bloqueoHora: string | null;
      reserva: null | {
        id: number;
        estado: string;
        fecha: string;
        hora: string;
        duracionMinutos: number;
        numeroPersonas: number;
        cliente: string;
      };
    }>;
  }> {
    await liberarEstadosMesaVencidos(this.mesasRepo);
    const mesas = await this.mesasRepo.find({
      where: { restaurante: { id: idRestaurante } },
      relations: { restaurante: true },
      order: { id: 'ASC' },
    });
    if (mesas.length === 0) {
      return { fecha, hora, duracionMinutos, mesas: [] };
    }

    const reservas = await this.consultaOcupacionEnInstante(fecha, hora)
      .leftJoinAndSelect('reserva.mesa', 'mesa')
      .leftJoinAndSelect('reserva.usuario', 'usuario')
      .andWhere('reserva.id_mesa IN (:...ids)', {
        ids: mesas.map((mesa) => mesa.id),
      })
      .orderBy('reserva.fecha', 'ASC')
      .addOrderBy('reserva.hora', 'ASC')
      .getMany();
    const reservaPorMesa = new Map<number, Reserva>();
    for (const reserva of reservas) {
      if (reserva.mesa && !reservaPorMesa.has(reserva.mesa.id)) {
        reservaPorMesa.set(reserva.mesa.id, reserva);
      }
    }

    const bloqueos = await bloqueosManualesEnHorario(
      mesas.map((mesa) => mesa.id),
      fecha,
      hora,
      0,
      (sql, params) => this.mesasRepo.query(sql, params),
    );
    const bloqueoPorMesa = new Map(
      bloqueos.map((bloqueo) => [bloqueo.id_mesa, bloqueo]),
    );

    return {
      fecha,
      hora,
      duracionMinutos,
      mesas: mesas.map((mesa) => {
        const reserva = reservaPorMesa.get(mesa.id);
        const bloqueo = bloqueoPorMesa.get(mesa.id);
        const estadoBase = estadoMesaEnHorario(mesa, fecha, hora, 0);
        const estado =
          estadoBase === 'inactiva'
            ? 'inactiva'
            : (bloqueo?.estado ?? estadoBase);
        const disponible = estado === 'libre' && !reserva;
        return {
          idMesa: mesa.id,
          numeroMesa: mesa.numeroMesa,
          capacidad: mesa.capacidad ?? 0,
          estado,
          disponible,
          bloqueoHora:
            estadoBase === 'inactiva' ? null : (bloqueo?.hora ?? null),
          reserva: reserva
            ? {
                id: reserva.id,
                estado: reserva.estado,
                fecha: reserva.fecha,
                hora: reserva.hora,
                duracionMinutos: reserva.duracionMinutos,
                numeroPersonas: reserva.numeroPersonas,
                cliente:
                  reserva.nombreContacto ??
                  `${reserva.usuario?.nombre ?? ''} ${reserva.usuario?.apellido ?? ''}`.trim(),
              }
            : null,
        };
      }),
    };
  }

  // Lista las reservas.
  listarTodas(): Promise<Reserva[]> {
    return this.reservasRepo.find({
      relations: { usuario: true, mesa: { restaurante: true } },
    });
  }

  // Busca una reserva por su identificador.
  async buscarPorId(id: number): Promise<Reserva> {
    const reserva = await this.reservasRepo.findOne({
      where: { id },
      relations: { usuario: true, mesa: { restaurante: true } },
    });
    if (!reserva) throw new NotFoundException(`Reserva #${id} no encontrada`);
    return reserva;
  }

  // Lista las reservas de un usuario.
  async listarPorUsuario(
    idUsuario: number,
  ): Promise<Array<Reserva & { cancelarHasta: string }>> {
    const reservas = await this.reservasRepo.find({
      where: { usuario: { id: idUsuario } },
      relations: { mesa: { restaurante: true } },
    });
    return reservas.map((reserva) => ({
      ...reserva,
      cancelarHasta: new Date(this.limiteCancelacion(reserva)).toISOString(),
    }));
  }

  // Lista las reservas de un restaurante.
  async listarPorRestaurante(idRestaurante: number): Promise<Reserva[]> {
    return this.reservasRepo.find({
      where: { mesa: { restaurante: { id: idRestaurante } } },
      relations: { usuario: true, mesa: true },
    });
  }

  // Actualiza una reserva.
  async actualizar(id: number, dto: ActualizarReservaDto, idActor?: number): Promise<Reserva> {
    const reservaInicial = await this.buscarPorId(id);
    const idMesaBloqueada = dto.idMesa ?? reservaInicial.mesa.id;
    let saved: Reserva;
    let changed = false;
    let nuevaNotificacion: Awaited<
      ReturnType<NotificacionesService['crearPorCambioDeReserva']>
    > | null = null;
    try {
      const resultado = await this.reservasRepo.manager.transaction(
        async (manager) => {
          if (idActor !== undefined)
            await manager.query("SELECT set_config('app.reserva_actor', $1, true)", [String(idActor)]);
          const mesasRepo = manager.getRepository(Mesa);
          await manager.query(
            'SELECT id_mesa FROM mesa WHERE id_mesa = $1 FOR UPDATE',
            [idMesaBloqueada],
          );
          const mesaBloqueada = await mesasRepo.findOne({
            where: { id: idMesaBloqueada },
            relations: { restaurante: true },
          });
          if (!mesaBloqueada) throw new NotFoundException('Mesa no encontrada');

          await manager.query(
            'SELECT id_reserva FROM reservas WHERE id_reserva = $1 FOR UPDATE',
            [id],
          );
          const reserva = await manager.findOne(Reserva, {
            where: { id },
            relations: {
              usuario: true,
              mesa: { restaurante: true },
            },
          });
          if (!reserva)
            throw new NotFoundException(`Reserva #${id} no encontrada`);
          if (dto.idMesa === undefined && reserva.mesa.id !== idMesaBloqueada) {
            throw new BadRequestException(
              'La reserva cambió de mesa. Actualiza e intenta nuevamente.',
            );
          }
          const estadoAnterior = reserva.estado;
          if (estadoAnterior === 'pendiente') {
            validarPlazoConfirmacion(
              reserva.fecha,
              reserva.hora,
              reserva.mesa.restaurante.zonaHoraria || 'America/La_Paz',
            );
          }
          // RF-12: el panel solo confirma o rechaza solicitudes pendientes.
          // Cancelación del cliente y finalización automática tienen sus propios flujos.
          if (
            dto.estado !== undefined &&
            dto.estado !== estadoAnterior &&
            !(
              estadoAnterior === 'pendiente' &&
              ['confirmada', 'rechazada'].includes(dto.estado)
            )
          ) {
            throw new BadRequestException(
              `No se permite cambiar una reserva de ${estadoAnterior} a ${dto.estado}`,
            );
          }

          if (dto.idMesa !== undefined) reserva.mesa = mesaBloqueada;
          if (dto.estado) reserva.estado = dto.estado;
          if (
            estadoAnterior === 'pendiente' &&
            reserva.estado === 'confirmada' &&
            !reserva.fechaConfirmacion
          ) {
            reserva.fechaConfirmacion = new Date();
          }
          if (dto.fecha) reserva.fecha = dto.fecha;
          if (dto.hora) reserva.hora = dto.hora;
          if (
            dto.duracionMinutos !== undefined &&
            dto.duracionMinutos !== DURACION_ESTADO_MESA_MINUTOS
          ) {
            throw new BadRequestException(
              'Las reservas duran exactamente 60 minutos',
            );
          }
          if (dto.duracionMinutos !== undefined)
            reserva.duracionMinutos = dto.duracionMinutos;
          if (dto.numeroPersonas) reserva.numeroPersonas = dto.numeroPersonas;
          if (dto.comentarios !== undefined)
            reserva.comentarios = dto.comentarios;

          if (['pendiente', 'confirmada'].includes(reserva.estado)) {
            const cambiaMesaUHorario =
              dto.idMesa !== undefined ||
              dto.fecha !== undefined ||
              dto.hora !== undefined ||
              dto.duracionMinutos !== undefined;
            this.validarCapacidadYEstadoMesa(
              {
                ...reserva.mesa,
                estado: estadoMesaEnHorario(
                  reserva.mesa,
                  reserva.fecha,
                  reserva.hora,
                  reserva.duracionMinutos,
                ),
              },
              reserva.numeroPersonas,
              cambiaMesaUHorario,
            );
            if (
              cambiaMesaUHorario &&
              (
                await bloqueosManualesEnHorario(
                  [reserva.mesa.id],
                  reserva.fecha,
                  reserva.hora,
                  reserva.duracionMinutos,
                  (sql, params) => manager.query(sql, params),
                )
              ).length
            ) {
              throw new BadRequestException(
                'La mesa está bloqueada manualmente en ese horario',
              );
            }
            await this.validarHorarioRestaurante(
              reserva.mesa.restaurante.id,
              reserva.fecha,
              reserva.hora,
              reserva.duracionMinutos,
            );
            if (
              await this.haySolapamiento(
                reserva.mesa.id,
                reserva.fecha,
                reserva.hora,
                reserva.duracionMinutos,
                reserva.id,
                manager.getRepository(Reserva),
              )
            ) {
              throw new BadRequestException(
                'La mesa no está disponible en la fecha y hora seleccionadas',
              );
            }
          }

          if (
            reserva.estado === 'pendiente' ||
            (estadoAnterior === 'pendiente' && reserva.estado === 'confirmada')
          ) {
            validarPlazoConfirmacion(
              reserva.fecha,
              reserva.hora,
              reserva.mesa.restaurante.zonaHoraria || 'America/La_Paz',
            );
          }
          const reservaGuardada = await manager.save(Reserva, reserva);
          changed = estadoAnterior !== reservaGuardada.estado;
          const aviso =
            changed &&
            reservaGuardada.usuario &&
            (reservaGuardada.estado === 'confirmada' ||
              reservaGuardada.estado === 'rechazada')
              ? await this.notificaciones.crearPorCambioDeReserva(
                  manager,
                  reservaGuardada,
                )
              : null;
          return { reservaGuardada, aviso };
        },
      );
      saved = resultado.reservaGuardada;
      nuevaNotificacion = resultado.aviso;
    } catch (error) {
      if (this.isSlotConflict(error)) {
        throw new BadRequestException(
          'La mesa no está disponible en la fecha y hora seleccionadas',
        );
      }
      throw error;
    }
    if (nuevaNotificacion)
      void this.notificaciones.enviarPush(nuevaNotificacion);
    if (changed)
      await this.reservasGateway.emitActualizacionReserva(
        saved.id,
        saved.estado,
        saved.mesa.restaurante.id,
        saved.usuario?.id ?? null,
      );
    return saved;
  }

  // Registra la llegada del cliente dentro de la tolerancia establecida.
  async registrarLlegada(id: number): Promise<Reserva> {
    const resultado = await this.reservasRepo.manager.transaction(
      async (manager) => {
        await manager.query(
          'SELECT id_reserva FROM reservas WHERE id_reserva = $1 FOR UPDATE',
          [id],
        );
        const reserva = await manager.findOne(Reserva, {
          where: { id },
          relations: { usuario: true, mesa: { restaurante: true } },
        });
        if (!reserva)
          throw new NotFoundException(`Reserva #${id} no encontrada`);
        if (reserva.estado !== 'confirmada') {
          throw new BadRequestException(
            'Solo se puede registrar la llegada de una reserva confirmada',
          );
        }
        if (reserva.fechaLlegada) return { reserva, cambio: false };

        const zona = reserva.mesa.restaurante.zonaHoraria || 'America/La_Paz';
        const ahora = Date.now();
        if (
          !estaDentroDeVentanaLlegada(reserva.fecha, reserva.hora, zona, ahora)
        ) {
          throw new BadRequestException(
            'La llegada solo puede registrarse desde 15 minutos antes y hasta 15 minutos después de la hora reservada',
          );
        }

        reserva.fechaLlegada = new Date(ahora);
        return { reserva: await manager.save(Reserva, reserva), cambio: true };
      },
    );

    if (resultado.cambio) {
      await this.reservasGateway.emitActualizacionReserva(
        resultado.reserva.id,
        resultado.reserva.estado,
        resultado.reserva.mesa.restaurante.id,
        resultado.reserva.usuario?.id ?? null,
      );
    }
    return resultado.reserva;
  }

  // Marca la inasistencia y libera la mesa para otros horarios disponibles.
  async marcarInasistencia(id: number, idActor?: number): Promise<Reserva> {
    const resultado = await this.reservasRepo.manager.transaction(
      async (manager) => {
        if (idActor !== undefined)
          await manager.query("SELECT set_config('app.reserva_actor', $1, true)", [String(idActor)]);
        await manager.query(
          'SELECT id_reserva FROM reservas WHERE id_reserva = $1 FOR UPDATE',
          [id],
        );
        const actual = await manager.findOne(Reserva, {
          where: { id },
          relations: { usuario: true, mesa: { restaurante: true } },
        });
        if (!actual)
          throw new NotFoundException(`Reserva #${id} no encontrada`);
        if (actual.estado !== 'confirmada') {
          throw new BadRequestException(
            'Solo se puede registrar la inasistencia de una reserva confirmada',
          );
        }
        if (actual.fechaLlegada) {
          throw new BadRequestException(
            'La llegada ya fue registrada para esta reserva',
          );
        }

        const zona = actual.mesa.restaurante.zonaHoraria || 'America/La_Paz';
        const limite = limiteLlegadaReserva(actual.fecha, actual.hora, zona);
        if (Date.now() <= limite) {
          throw new BadRequestException(
            `La inasistencia se puede marcar después de los ${TOLERANCIA_LLEGADA_MINUTOS} minutos de tolerancia`,
          );
        }

        actual.estado = 'no_asistio';
        const reserva = await manager.save(Reserva, actual);
        const notificacion = reserva.usuario
          ? await this.notificaciones.crearPorInasistencia(manager, reserva)
          : null;
        return { reserva, notificacion };
      },
    );

    if (resultado.notificacion) {
      void this.notificaciones.enviarPush(resultado.notificacion);
    }
    const { reserva } = resultado;
    await this.reservasGateway.emitActualizacionReserva(
      reserva.id,
      reserva.estado,
      reserva.mesa.restaurante.id,
      reserva.usuario?.id ?? null,
    );
    return reserva;
  }

  // Cancela una reserva desde el restaurante y comunica el cambio.
  async eliminar(id: number, idActor?: number): Promise<void> {
    const cancelada = await this.reservasRepo.manager.transaction(
      async (manager) => {
        if (idActor !== undefined)
          await manager.query("SELECT set_config('app.reserva_actor', $1, true)", [String(idActor)]);
        await manager.query(
          'SELECT id_reserva FROM reservas WHERE id_reserva = $1 FOR UPDATE',
          [id],
        );
        const reserva = await manager.findOne(Reserva, {
          where: { id },
          relations: { usuario: true, mesa: { restaurante: true } },
        });
        if (!reserva)
          throw new NotFoundException(`Reserva #${id} no encontrada`);
        if (reserva.estado === 'cancelada') return null;
        if (!['pendiente', 'confirmada'].includes(reserva.estado)) {
          throw new BadRequestException('Esta reserva ya no se puede cancelar');
        }
        reserva.estado = 'cancelada';
        reserva.fechaCancelacion = new Date();
        reserva.motivoCancelacion = 'Cancelada por el restaurante';
        await manager.save(Reserva, reserva);
        return {
          id: reserva.id,
          idUsuario: reserva.usuario?.id ?? null,
          idRestaurante: reserva.mesa.restaurante.id,
        };
      },
    );
    if (cancelada) {
      await this.reservasGateway.emitActualizacionReserva(
        cancelada.id,
        'cancelada',
        cancelada.idRestaurante,
        cancelada.idUsuario,
      );
    }
  }

  // Cancela una reserva solicitada por su usuario.
  async cancelarPorUsuario(
    id: number,
    idUsuario: number,
    motivoCancelacion?: string,
  ): Promise<{ id: number; estado: string }> {
    const cancelada = await this.reservasRepo.manager.transaction(
      async (manager) => {
        await manager.query("SELECT set_config('app.reserva_actor', $1, true)", [String(idUsuario)]);
        await manager.query(
          'SELECT id_reserva FROM reservas WHERE id_reserva = $1 FOR UPDATE',
          [id],
        );
        const actual = await manager.findOne(Reserva, {
          where: { id },
          relations: { usuario: true, mesa: { restaurante: true } },
        });
        if (!actual || actual.usuario?.id !== idUsuario) {
          throw new NotFoundException('Reserva no encontrada');
        }
        if (!['pendiente', 'confirmada'].includes(actual.estado)) {
          throw new BadRequestException('Esta reserva ya no se puede cancelar');
        }
        if (Date.now() >= this.limiteCancelacion(actual)) {
          throw new BadRequestException(
            'Solo puedes cancelar hasta 15 minutos antes de la reserva',
          );
        }
        actual.estado = 'cancelada';
        actual.fechaCancelacion = new Date();
        actual.motivoCancelacion =
          motivoCancelacion?.trim() || 'Cancelada por el cliente';
        await manager.save(Reserva, actual);
        return {
          id: actual.id,
          estado: actual.estado,
          idRestaurante: actual.mesa.restaurante.id,
        };
      },
    );

    await this.reservasGateway.emitActualizacionReserva(
      cancelada.id,
      cancelada.estado,
      cancelada.idRestaurante,
      idUsuario,
    );
    return { id: cancelada.id, estado: cancelada.estado };
  }

  // Calcula el plazo máximo para cancelar una reserva.
  private limiteCancelacion(reserva: Reserva): number {
    const zonaHoraria =
      reserva.mesa.restaurante.zonaHoraria || 'America/La_Paz';
    return (
      instanteEnZonaHoraria(
        reserva.fecha,
        reserva.hora,
        zonaHoraria,
      ).getTime() -
      15 * 60 * 1000
    );
  }

  // Comprueba si dos intervalos de reserva se solapan.
  private isSlotConflict(error: unknown): boolean {
    const dbError = error as {
      code?: string;
      constraint?: string;
      driverError?: { code?: string; constraint?: string };
    };
    const cause = dbError?.driverError ?? dbError;
    return (
      (cause?.code === '23P01' &&
        cause?.constraint === 'ex_reserva_mesa_intervalo_activo') ||
      (cause?.code === '23505' &&
        cause?.constraint === 'uq_reserva_mesa_horario_activa')
    );
  }

  // Comprueba si una mesa ya tiene una reserva en ese horario.
  private async haySolapamiento(
    idMesa: number,
    fecha: string,
    hora: string,
    duracionMinutos: number,
    excluirId?: number,
    reservasRepo: Repository<Reserva> = this.reservasRepo,
  ): Promise<boolean> {
    const consulta = this.consultaSolapamientos(
      fecha,
      hora,
      duracionMinutos,
      reservasRepo,
    ).andWhere('reserva.id_mesa = :idMesa', { idMesa });
    if (excluirId !== undefined) {
      consulta.andWhere('reserva.id_reserva <> :excluirId', { excluirId });
    }
    return (await consulta.getCount()) > 0;
  }

  // Prepara la consulta de reservas que se solapan.
  private consultaSolapamientos(
    fecha: string,
    hora: string,
    duracionMinutos: number,
    reservasRepo: Repository<Reserva> = this.reservasRepo,
  ): SelectQueryBuilder<Reserva> {
    return reservasRepo
      .createQueryBuilder('reserva')
      .where("reserva.estado IN ('pendiente', 'confirmada')")
      .andWhere(
        `reserva.fecha + reserva.hora - (:margenPrevioReserva * INTERVAL '1 minute') <
         CAST(:fecha AS date) + CAST(:hora AS time) +
         (:duracionMinutos * INTERVAL '1 minute')`,
        {
          fecha,
          hora,
          duracionMinutos,
          margenPrevioReserva: MARGEN_PREVIO_RESERVA_MINUTOS,
        },
      )
      .andWhere(
        `reserva.fecha + reserva.hora +
         (reserva.duracion_minutos * INTERVAL '1 minute') >
         CAST(:fecha AS date) + CAST(:hora AS time)`,
        { fecha, hora },
      );
  }

  /**
   * La vista de mesas representa la ocupación en un instante concreto. Una
   * reserva empieza a bloquear 30 minutos antes de su hora y deja de bloquear
   * al llegar a su hora de fin (intervalo [inicio - 30 min, fin)).
   */
  private consultaOcupacionEnInstante(
    fecha: string,
    hora: string,
    reservasRepo: Repository<Reserva> = this.reservasRepo,
  ): SelectQueryBuilder<Reserva> {
    return reservasRepo
      .createQueryBuilder('reserva')
      .where("reserva.estado IN ('pendiente', 'confirmada')")
      .andWhere(
        `reserva.fecha + reserva.hora - (:margenPrevioReserva * INTERVAL '1 minute') <=
         CAST(:fecha AS date) + CAST(:hora AS time)`,
        { fecha, hora, margenPrevioReserva: MARGEN_PREVIO_RESERVA_MINUTOS },
      )
      .andWhere(
        `reserva.fecha + reserva.hora +
         (reserva.duracion_minutos * INTERVAL '1 minute') >
         CAST(:fecha AS date) + CAST(:hora AS time)`,
        { fecha, hora },
      );
  }

  // Valida la capacidad y el estado de la mesa.
  private validarCapacidadYEstadoMesa(
    mesa: Mesa,
    numeroPersonas: number,
    requiereMesaLibre = true,
  ): void {
    if (
      mesa.estado === 'inactiva' ||
      (requiereMesaLibre && mesa.estado !== 'libre')
    ) {
      throw new BadRequestException('La mesa seleccionada no está disponible');
    }
    if (!mesa.capacidad || numeroPersonas > mesa.capacidad) {
      throw new BadRequestException(
        `La mesa seleccionada tiene capacidad para ${mesa.capacidad ?? 0} personas`,
      );
    }
  }

  // Convierte una hora a minutos.
  private minutos(hora: string): number {
    const [horas, minutos] = hora.split(':').map(Number);
    return horas * 60 + minutos;
  }

  // Comprueba que la reserva respete el horario del restaurante.
  private async validarHorarioRestaurante(
    idRestaurante: number,
    fecha: string,
    hora: string,
    duracionMinutos: number,
  ): Promise<void> {
    const inicio = this.minutos(hora);
    const fin = inicio + duracionMinutos;
    if (fin > 24 * 60) {
      throw new BadRequestException(
        'La reserva no puede extenderse al día siguiente.',
      );
    }

    const excepcion = await this.excepcionesRepo.findOne({
      where: { restaurante: { id: idRestaurante }, fecha },
    });
    if (excepcion?.cerrado) {
      throw new BadRequestException(
        excepcion.motivo || 'El restaurante está cerrado en esa fecha.',
      );
    }

    let franjas: Array<{ horaInicio: string; horaFin: string }>;
    if (excepcion?.horaInicio && excepcion.horaFin) {
      franjas = [
        {
          horaInicio: excepcion.horaInicio,
          horaFin: excepcion.horaFin,
        },
      ];
    } else {
      const diaSemana = (new Date(`${fecha}T00:00:00Z`).getUTCDay() + 6) % 7;
      franjas = await this.horariosRepo.find({
        where: { restaurante: { id: idRestaurante }, diaSemana },
      });
    }

    const dentroDeHorario = franjas.some(
      (franja) =>
        inicio >= this.minutos(franja.horaInicio) &&
        fin <= this.minutos(franja.horaFin),
    );
    if (!dentroDeHorario) {
      throw new BadRequestException(
        'La reserva queda fuera del horario de atención.',
      );
    }
  }
}
