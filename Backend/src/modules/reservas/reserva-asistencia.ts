import { instanteEnZonaHoraria } from '../mesa/mesa-estado';

export const TOLERANCIA_LLEGADA_MINUTOS = 15;
export const ANTICIPACION_REGISTRO_LLEGADA_MINUTOS = 15;

// Calcula el último instante permitido para registrar la llegada.
export function limiteLlegadaReserva(
  fecha: string,
  hora: string,
  zonaHoraria: string,
): number {
  return (
    instanteEnZonaHoraria(fecha, hora, zonaHoraria).getTime() +
    TOLERANCIA_LLEGADA_MINUTOS * 60_000
  );
}

// La llegada se acepta desde quince minutos antes hasta quince minutos después.
export function estaDentroDeVentanaLlegada(
  fecha: string,
  hora: string,
  zonaHoraria: string,
  ahora = Date.now(),
): boolean {
  const inicio = instanteEnZonaHoraria(fecha, hora, zonaHoraria).getTime();
  const inicioVentana = inicio - ANTICIPACION_REGISTRO_LLEGADA_MINUTOS * 60_000;
  return (
    ahora >= inicioVentana &&
    ahora <= limiteLlegadaReserva(fecha, hora, zonaHoraria)
  );
}
