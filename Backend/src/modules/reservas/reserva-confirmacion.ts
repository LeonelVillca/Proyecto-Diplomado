import { BadRequestException } from '@nestjs/common';
import { instanteEnZonaHoraria } from '../mesa/mesa-estado';

export const ANTICIPACION_CONFIRMACION_MINUTOS = 30;
export const MOTIVO_SIN_CONFIRMACION =
  'Cancelación automática por falta de confirmación del restaurante';

// Impide crear o confirmar solicitudes cuyo plazo de respuesta ya terminó.
export function validarPlazoConfirmacion(
  fecha: string,
  hora: string,
  zonaHoraria = 'America/La_Paz',
): void {
  const inicio = instanteEnZonaHoraria(fecha, hora, zonaHoraria).getTime();
  if (inicio - ANTICIPACION_CONFIRMACION_MINUTOS * 60000 <= Date.now()) {
    throw new BadRequestException(
      'El plazo de confirmación terminó. Elige un horario con más de 30 minutos de anticipación.',
    );
  }
}
