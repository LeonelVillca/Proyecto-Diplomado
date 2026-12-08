import {
  Injectable,
  Logger,
  OnModuleDestroy,
  OnModuleInit,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { Reserva } from './reserva.entity';
import { ReservasGateway } from './reservas.gateway';
import { NotificacionesService } from '../notificaciones/notificaciones.service';
import { Notificacion } from '../notificaciones/notificacion.entity';
import {
  ANTICIPACION_CONFIRMACION_MINUTOS,
  MOTIVO_SIN_CONFIRMACION,
} from './reserva-confirmacion';

type Cancelada = {
  id: number;
  idUsuario: number | null;
  idRestaurante: number;
  idNotificacion: string | null;
  titulo: string | null;
  mensaje: string | null;
};

@Injectable()
export class ReservasVencimientoService
  implements OnModuleInit, OnModuleDestroy
{
  private readonly logger = new Logger(ReservasVencimientoService.name);
  private temporizador?: ReturnType<typeof setInterval>;
  private ejecucion?: Promise<number>;

  constructor(
    @InjectRepository(Reserva)
    private readonly reservasRepo: Repository<Reserva>,
    private readonly gateway: ReservasGateway,
    private readonly notificaciones: NotificacionesService,
  ) {}

  // Cancela al iniciar el backend y revisa el plazo cada 30 segundos.
  onModuleInit(): void {
    const revisar = () => {
      void this.cancelarPendientesVencidas().catch((error: unknown) =>
        this.logger.error(
          'No se pudieron cancelar las reservas sin confirmar',
          error,
        ),
      );
    };
    this.temporizador = setInterval(revisar, 30_000);
    this.temporizador.unref();
    revisar();
  }

  onModuleDestroy(): void {
    if (this.temporizador) clearInterval(this.temporizador);
  }

  // Evita superponer ejecuciones dentro de una misma instancia.
  async cancelarPendientesVencidas(): Promise<number> {
    if (this.ejecucion) return this.ejecucion;
    const ejecucion = this.cancelarYNotificar();
    this.ejecucion = ejecucion;
    try {
      return await ejecucion;
    } finally {
      if (this.ejecucion === ejecucion) this.ejecucion = undefined;
    }
  }

  private async cancelarYNotificar(): Promise<number> {
    // Cancelación y aviso persistente son una sola operación atómica. El filtro
    // de estado impide avisos duplicados, incluso con varias instancias.
    const canceladas: Cancelada[] = await this.reservasRepo.query(
      `
      WITH canceladas AS (
        UPDATE reservas AS r
        SET estado = 'cancelada', motivo_cancelacion = $1,
            fecha_cancelacion = NOW(), actualizado_at = NOW()
        FROM mesa AS m, restaurante AS restaurante
        WHERE r.id_mesa = m.id_mesa
          AND m.id_restaurante = restaurante.id_restaurante
          AND r.estado = 'pendiente'
          AND ((r.fecha + r.hora) AT TIME ZONE
            COALESCE(NULLIF(restaurante.zona_horaria, ''), 'America/La_Paz'))
            - ($2 * INTERVAL '1 minute') <= NOW()
        RETURNING r.id_reserva AS id, r.id_usuario,
          m.id_restaurante, restaurante.nombre, r.fecha, r.hora
      ), avisos AS (
        INSERT INTO notificacion (id_usuario, id_reserva, tipo, titulo, mensaje)
        SELECT id_usuario, id, 'reserva_sin_confirmar',
          'Reserva cancelada por falta de confirmación',
          'Tu reserva en ' || nombre || ' para el ' || fecha::text || ' a las ' ||
          to_char(hora, 'HH24:MI') || ' se canceló automáticamente porque el restaurante no la confirmó antes del límite de 30 minutos. Puedes elegir otro horario o restaurante.'
        FROM canceladas WHERE id_usuario IS NOT NULL
        RETURNING id_notificacion, id_reserva, titulo, mensaje
      )
      SELECT c.id, c.id_usuario AS "idUsuario", c.id_restaurante AS "idRestaurante",
        a.id_notificacion::text AS "idNotificacion", a.titulo, a.mensaje
      FROM canceladas c LEFT JOIN avisos a ON a.id_reserva = c.id
    `,
      [MOTIVO_SIN_CONFIRMACION, ANTICIPACION_CONFIRMACION_MINUTOS],
    );

    await Promise.all(
      canceladas.map(async (reserva) => {
        await this.gateway
          .emitActualizacionReserva(
            reserva.id,
            'cancelada',
            reserva.idRestaurante,
            reserva.idUsuario,
          )
          .catch((error: unknown) =>
            this.logger.error('No se pudo comunicar la cancelación', error),
          );
        if (reserva.idUsuario !== null && reserva.idNotificacion) {
          const aviso = Object.assign(new Notificacion(), {
            id: reserva.idNotificacion,
            tipo: 'reserva_sin_confirmar' as const,
            usuario: { id: reserva.idUsuario },
            reserva: { id: reserva.id },
            titulo: reserva.titulo!,
            mensaje: reserva.mensaje!,
          });
          await this.notificaciones
            .enviarPush(aviso)
            .catch((error: unknown) =>
              this.logger.error(
                'No se pudo enviar el aviso de cancelación',
                error,
              ),
            );
        }
      }),
    );
    return canceladas.length;
  }
}
