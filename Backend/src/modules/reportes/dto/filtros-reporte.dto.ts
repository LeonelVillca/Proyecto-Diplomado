import { IsIn, IsOptional, Matches } from 'class-validator';

export const ESTADOS_REPORTE = [
  'pendiente',
  'confirmada',
  'rechazada',
  'cancelada',
  'finalizada',
  'no_asistio',
] as const;

export class FiltrosReporteDto {
  @Matches(/^\d{4}-\d{2}-\d{2}$/)
  desde: string;

  @Matches(/^\d{4}-\d{2}-\d{2}$/)
  hasta: string;

  @IsOptional()
  @IsIn(['dia', 'mes', 'periodo'])
  agrupacion?: 'dia' | 'mes' | 'periodo';

  @IsOptional()
  @IsIn(['todos', 'app', 'telefono', 'whatsapp', 'presencial'])
  origen?: 'todos' | 'app' | 'telefono' | 'whatsapp' | 'presencial';

  @IsOptional()
  @IsIn(['todos', ...ESTADOS_REPORTE])
  estado?: 'todos' | (typeof ESTADOS_REPORTE)[number];
}
