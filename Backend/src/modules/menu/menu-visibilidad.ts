import { FindOptionsWhere, In } from 'typeorm';
import { AccesoRestaurante } from '../usuario-restaurante/usuario-restaurante-acceso.service';
import { Menu } from './menu.entity';

export function filtrosMenuVisible(
  acceso: AccesoRestaurante,
): FindOptionsWhere<Menu>[] {
  if (acceso.adminSistema) return [{}];

  const filtros: FindOptionsWhere<Menu>[] = [{ disponibilidad: true }];
  if (acceso.adminRestaurante && acceso.restaurantesAsignados.size > 0) {
    filtros.push({
      restaurante: { id: In([...acceso.restaurantesAsignados]) },
    });
  }
  return filtros;
}
