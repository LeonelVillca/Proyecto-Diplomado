import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { DataSource } from 'typeorm';
import { FiltrosReporteDto } from './dto/filtros-reporte.dto';

type Fila = Record<string, unknown>;

const NUMERICOS = [
  'totalReservas',
  'pendientes',
  'confirmadas',
  'rechazadas',
  'canceladas',
  'finalizadas',
  'inasistencias',
  'personas',
  'mesasUtilizadas',
  'minutosReservados',
  'utilizacionPorcentaje',
  'minutosDisponibles',
  'porcentaje',
  'promedioConfirmacionMinutos',
  'clientesRecurrentes',
  'calificacionMedia',
  'cantidadResenas',
  'reservas',
  'minutos',
  'diaSemana',
  'hora',
  'calificacion',
  'cantidad',
];

@Injectable()
export class ReportesService {
  constructor(private readonly dataSource: DataSource) {}

  async obtenerReporte(idRestaurante: number, filtros: FiltrosReporteDto) {
    const desde = this.fechaValida(filtros.desde);
    const hasta = this.fechaValida(filtros.hasta);
    if (desde > hasta) {
      throw new BadRequestException(
        'La fecha inicial no puede superar la final',
      );
    }
    const dias = Math.floor((hasta - desde) / 86_400_000) + 1;
    if (dias > 366) {
      throw new BadRequestException(
        'El periodo máximo del reporte es de 366 días',
      );
    }

    const restaurante = await this.dataSource.query(
      `SELECT id_restaurante AS id, nombre, logo
       FROM restaurante
       WHERE id_restaurante = $1 AND eliminado_at IS NULL`,
      [idRestaurante],
    );
    if (!restaurante.length) {
      throw new NotFoundException('Restaurante no encontrado');
    }

    const agrupacion = filtros.agrupacion ?? (dias > 90 ? 'mes' : 'dia');
    const origen =
      filtros.origen && filtros.origen !== 'todos' ? filtros.origen : null;
    const estado =
      filtros.estado && filtros.estado !== 'todos' ? filtros.estado : null;
    const parametros = [
      idRestaurante,
      filtros.desde,
      filtros.hasta,
      origen,
      estado,
    ];
    const agrupacionSql = agrupacion === 'mes' ? 'month' : 'day';
    const expresionPeriodo =
      agrupacion === 'periodo'
        ? '$2::date'
        : `date_trunc('${agrupacionSql}', r.fecha::timestamp)::date`;

    const [
      resumenRows,
      porPeriodo,
      porDia,
      porHora,
      motivos,
      usoMesas,
      recurrentes,
      tendenciaResenas,
      distribucionResenas,
      comparacion,
    ] = await Promise.all([
      this.consultarResumen(parametros),
      this.dataSource.query(
        `SELECT ${expresionPeriodo} AS periodo,
                COUNT(*)::int AS reservas,
                COALESCE(SUM(r.numero_personas), 0)::int AS personas
         FROM reservas r JOIN mesa m ON m.id_mesa = r.id_mesa
         WHERE ${this.whereReservas()}
         GROUP BY 1 ORDER BY 1`,
        parametros,
      ),
      this.dataSource.query(
        `SELECT EXTRACT(ISODOW FROM r.fecha)::int AS "diaSemana",
                COUNT(*)::int AS reservas
         FROM reservas r JOIN mesa m ON m.id_mesa = r.id_mesa
         WHERE ${this.whereReservas()}
         GROUP BY 1 ORDER BY 1`,
        parametros,
      ),
      this.dataSource.query(
        `SELECT EXTRACT(HOUR FROM r.hora)::int AS hora,
                COUNT(*)::int AS reservas
         FROM reservas r JOIN mesa m ON m.id_mesa = r.id_mesa
         WHERE ${this.whereReservas()}
         GROUP BY 1 ORDER BY 1`,
        parametros,
      ),
      this.dataSource.query(
        `SELECT COALESCE(NULLIF(BTRIM(r.motivo_cancelacion), ''), 'Sin motivo registrado') AS motivo,
                COUNT(*)::int AS cantidad
         FROM reservas r JOIN mesa m ON m.id_mesa = r.id_mesa
         WHERE ${this.whereReservas()} AND r.estado = 'cancelada'
         GROUP BY 1 ORDER BY cantidad DESC, motivo`,
        parametros,
      ),
      this.dataSource.query(
        `SELECT m.id_mesa AS id, m.numero_mesa AS mesa,
                COUNT(r.id_reserva)::int AS reservas,
                COALESCE(SUM(r.duracion_minutos), 0)::int AS minutos,
                COALESCE(MAX(disponibilidad.minutos), 0)::int AS "minutosDisponibles",
                CASE WHEN COALESCE(MAX(disponibilidad.minutos), 0) = 0 THEN 0
                  ELSE ROUND((COALESCE(SUM(r.duracion_minutos), 0) * 100.0 /
                    MAX(disponibilidad.minutos))::numeric, 1)
                END AS porcentaje
         FROM mesa m
         CROSS JOIN LATERAL (
           SELECT COALESCE(SUM(EXTRACT(EPOCH FROM (h.hora_fin - h.hora_inicio)) / 60), 0) AS minutos
           FROM generate_series($2::date, $3::date, INTERVAL '1 day') AS dia(fecha)
           JOIN horario_atencion h ON h.id_restaurante = $1
             AND h.dia_semana = EXTRACT(ISODOW FROM dia.fecha)::int - 1
         ) disponibilidad
         LEFT JOIN reservas r ON r.id_mesa = m.id_mesa
           AND r.fecha BETWEEN $2::date AND $3::date
           AND ($4::text IS NULL OR r.origen = $4)
           AND ($5::text IS NULL OR r.estado = $5)
           AND r.estado IN ('pendiente', 'confirmada', 'finalizada')
         WHERE m.id_restaurante = $1 AND m.estado <> 'inactiva'
         GROUP BY m.id_mesa, m.numero_mesa
         ORDER BY minutos DESC, reservas DESC, m.numero_mesa`,
        parametros,
      ),
      this.dataSource.query(
        `SELECT COUNT(*)::int AS "clientesRecurrentes"
         FROM (
           SELECT r.id_usuario
           FROM reservas r JOIN mesa m ON m.id_mesa = r.id_mesa
           WHERE ${this.whereReservas()}
             AND r.id_usuario IS NOT NULL
             AND r.estado IN ('confirmada', 'finalizada')
           GROUP BY r.id_usuario
           HAVING COUNT(*) >= 2
         ) clientes`,
        parametros,
      ),
      this.dataSource.query(
        `SELECT ${
          agrupacion === 'periodo'
            ? '$2::date'
            : `date_trunc('${agrupacionSql}', resena.fecha)::date`
        } AS periodo,
                ROUND(AVG(resena.calificacion)::numeric, 2) AS promedio,
                COUNT(*)::int AS cantidad
         FROM resenas resena
         WHERE resena.id_restaurante = $1
           AND resena.fecha::date BETWEEN $2::date AND $3::date
         GROUP BY 1 ORDER BY 1`,
        [idRestaurante, filtros.desde, filtros.hasta],
      ),
      this.dataSource.query(
        `SELECT calificacion, COUNT(*)::int AS cantidad
         FROM resenas
         WHERE id_restaurante = $1 AND fecha::date BETWEEN $2::date AND $3::date
         GROUP BY calificacion ORDER BY calificacion`,
        [idRestaurante, filtros.desde, filtros.hasta],
      ),
      this.consultarComparacion(idRestaurante, filtros, dias),
    ]);

    const resumen = this.normalizarFila(resumenRows[0] ?? {});
    resumen.clientesRecurrentes = Number(
      recurrentes[0]?.clientesRecurrentes ?? 0,
    );
    resumen.calificacionMedia = Number(resumenRows[0]?.calificacionMedia ?? 0);

    return {
      restaurante: restaurante[0],
      filtros: {
        desde: filtros.desde,
        hasta: filtros.hasta,
        agrupacion,
        origen: origen ?? 'todos',
        estado: estado ?? 'todos',
      },
      resumen,
      reservasPorPeriodo: porPeriodo.map((fila: Fila) =>
        this.normalizarFila(fila),
      ),
      demandaPorDia: porDia.map((fila: Fila) => this.normalizarFila(fila)),
      demandaPorHora: porHora.map((fila: Fila) => this.normalizarFila(fila)),
      motivosCancelacion: motivos.map((fila: Fila) =>
        this.normalizarFila(fila),
      ),
      usoMesas: usoMesas.map((fila: Fila) => this.normalizarFila(fila)),
      tendenciaResenas: tendenciaResenas.map((fila: Fila) => ({
        ...this.normalizarFila(fila),
        promedio: Number(fila.promedio ?? 0),
      })),
      distribucionResenas: distribucionResenas.map((fila: Fila) =>
        this.normalizarFila(fila),
      ),
      comparacion,
    };
  }

  private whereReservas(): string {
    return `m.id_restaurante = $1
      AND r.fecha BETWEEN $2::date AND $3::date
      AND ($4::text IS NULL OR r.origen = $4)
      AND ($5::text IS NULL OR r.estado = $5)`;
  }

  private consultarResumen(parametros: unknown[]): Promise<Fila[]> {
    return this.dataSource.query(
      `WITH resumen_reservas AS (
         SELECT COUNT(*)::int AS "totalReservas",
              COUNT(*) FILTER (WHERE r.estado = 'pendiente')::int AS pendientes,
              COUNT(*) FILTER (WHERE r.estado = 'confirmada')::int AS confirmadas,
              COUNT(*) FILTER (WHERE r.estado = 'rechazada')::int AS rechazadas,
              COUNT(*) FILTER (WHERE r.estado = 'cancelada')::int AS canceladas,
              COUNT(*) FILTER (WHERE r.estado = 'finalizada')::int AS finalizadas,
              COUNT(*) FILTER (WHERE r.estado = 'no_asistio')::int AS inasistencias,
              COALESCE(SUM(r.numero_personas), 0)::int AS personas,
              COUNT(DISTINCT r.id_mesa) FILTER
                (WHERE r.estado IN ('pendiente', 'confirmada', 'finalizada'))::int AS "mesasUtilizadas",
              COALESCE(SUM(r.duracion_minutos) FILTER
                (WHERE r.estado IN ('pendiente', 'confirmada', 'finalizada')), 0)::int AS "minutosReservados",
              ROUND((AVG(EXTRACT(EPOCH FROM (r.fecha_confirmacion - r.fecha_creacion)) / 60)
                FILTER (WHERE r.fecha_confirmacion IS NOT NULL))::numeric, 1) AS "promedioConfirmacionMinutos"
       FROM reservas r JOIN mesa m ON m.id_mesa = r.id_mesa
       WHERE ${this.whereReservas()}
       ), resumen_resenas AS (
         SELECT ROUND(AVG(calificacion)::numeric, 2) AS "calificacionMedia",
                COUNT(*)::int AS "cantidadResenas"
         FROM resenas
         WHERE id_restaurante = $1 AND fecha::date BETWEEN $2::date AND $3::date
       )
       SELECT rr.*, rt."calificacionMedia", rt."cantidadResenas",
         CASE WHEN disponibilidad.minutos_por_mesa * disponibilidad.mesas_activas = 0 THEN 0
           ELSE ROUND((rr."minutosReservados" * 100.0 /
             (disponibilidad.minutos_por_mesa * disponibilidad.mesas_activas))::numeric, 1)
         END AS "utilizacionPorcentaje",
         ROUND((disponibilidad.minutos_por_mesa * disponibilidad.mesas_activas)::numeric, 0)::int
           AS "minutosDisponibles"
       FROM resumen_reservas rr CROSS JOIN resumen_resenas rt
       CROSS JOIN LATERAL (
         SELECT
           COALESCE((
             SELECT SUM(EXTRACT(EPOCH FROM (h.hora_fin - h.hora_inicio)) / 60)
             FROM generate_series($2::date, $3::date, INTERVAL '1 day') AS dia(fecha)
             JOIN horario_atencion h ON h.id_restaurante = $1
               AND h.dia_semana = EXTRACT(ISODOW FROM dia.fecha)::int - 1
           ), 0) AS minutos_por_mesa,
           (SELECT COUNT(*) FROM mesa m
            WHERE m.id_restaurante = $1 AND m.estado <> 'inactiva') AS mesas_activas
       ) disponibilidad`,
      parametros,
    );
  }

  private async consultarComparacion(
    idRestaurante: number,
    filtros: FiltrosReporteDto,
    dias: number,
  ) {
    const hastaActual = this.fechaValida(filtros.desde) - 86_400_000;
    const desdeAnterior = hastaActual - (dias - 1) * 86_400_000;
    const desde = this.isoFecha(desdeAnterior);
    const hasta = this.isoFecha(hastaActual);
    const origen =
      filtros.origen && filtros.origen !== 'todos' ? filtros.origen : null;
    const estado =
      filtros.estado && filtros.estado !== 'todos' ? filtros.estado : null;
    const [reservas, resenas] = await Promise.all([
      this.dataSource.query(
        `SELECT COUNT(*)::int AS reservas,
                COALESCE(SUM(r.numero_personas), 0)::int AS personas
         FROM reservas r JOIN mesa m ON m.id_mesa = r.id_mesa
         WHERE m.id_restaurante = $1 AND r.fecha BETWEEN $2::date AND $3::date
           AND ($4::text IS NULL OR r.origen = $4)
           AND ($5::text IS NULL OR r.estado = $5)`,
        [idRestaurante, desde, hasta, origen, estado],
      ),
      this.dataSource.query(
        `SELECT ROUND(AVG(calificacion)::numeric, 2) AS promedio,
                COUNT(*)::int AS cantidad
         FROM resenas
         WHERE id_restaurante = $1 AND fecha::date BETWEEN $2::date AND $3::date`,
        [idRestaurante, desde, hasta],
      ),
    ]);
    return {
      periodoAnterior: { desde, hasta },
      reservas: this.normalizarFila(reservas[0] ?? {}),
      resenas: {
        promedio: Number(resenas[0]?.promedio ?? 0),
        cantidad: Number(resenas[0]?.cantidad ?? 0),
      },
    };
  }

  private normalizarFila(fila: Fila): Fila {
    const salida = { ...fila };
    for (const campo of NUMERICOS) {
      if (campo in salida && salida[campo] !== null) {
        salida[campo] = Number(salida[campo]);
      }
    }
    return salida;
  }

  private fechaValida(fecha: string): number {
    const fechaMs = Date.parse(`${fecha}T00:00:00Z`);
    if (
      !Number.isFinite(fechaMs) ||
      new Date(fechaMs).toISOString().slice(0, 10) !== fecha
    ) {
      throw new BadRequestException(
        'Indica una fecha válida en formato AAAA-MM-DD',
      );
    }
    return fechaMs;
  }

  private isoFecha(fechaMs: number): string {
    return new Date(fechaMs).toISOString().slice(0, 10);
  }
}
