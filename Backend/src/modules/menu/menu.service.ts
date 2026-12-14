import { Injectable, NotFoundException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { Menu } from './menu.entity';
import { CrearMenuDto } from './dto/crear-menu.dto';
import { ActualizarMenuDto } from './dto/actualizar-menu.dto';
import { Restaurante } from '../restaurante/restaurante.entity';
import { PlatoService } from '../plato/plato.service';
import { AccesoRestaurante } from '../usuario-restaurante/usuario-restaurante-acceso.service';
import { filtrosMenuVisible } from './menu-visibilidad';

@Injectable()
export class MenuService {
  // Recibe los servicios y repositorios que necesita esta clase.
  constructor(
    @InjectRepository(Menu)
    private readonly menuRepository: Repository<Menu>,
    private readonly platoService: PlatoService,
  ) {}

  // Crea un menú.
  async crear(dto: CrearMenuDto): Promise<Menu> {
    const id = await this.menuRepository.manager.transaction(
      async (manager) => {
        const restaurante = await manager.findOneBy(Restaurante, {
          id: dto.idRestaurante,
        });
        if (!restaurante) {
          throw new NotFoundException(
            `Restaurante con id ${dto.idRestaurante} no encontrado`,
          );
        }

        const platos = dto.platos;
        const datos = {
          nombre: dto.nombre,
          descripcion: dto.descripcion,
          tipo: dto.tipo,
          disponibilidad: dto.disponibilidad,
        };
        const savedMenu = await manager.save(
          manager.create(Menu, { ...datos, restaurante }),
        );
        if (platos?.length) {
          await this.platoService.crearEnMenu(manager, savedMenu, platos);
        }
        return savedMenu.id;
      },
    );
    return this.buscarPorId(id);
  }

  // Lista los menús.
  listarTodos(acceso: AccesoRestaurante): Promise<Menu[]> {
    return this.menuRepository.find({
      where: filtrosMenuVisible(acceso),
      relations: { restaurante: true, platos: true },
    });
  }

  // Busca un menú por su identificador.
  async buscarPorId(id: number, acceso?: AccesoRestaurante): Promise<Menu> {
    const menu = await this.menuRepository.findOne({
      where: acceso
        ? filtrosMenuVisible(acceso).map((filtro) => ({ ...filtro, id }))
        : { id },
      relations: { restaurante: true, platos: true },
    });
    if (!menu) {
      throw new NotFoundException(`Menú con id ${id} no encontrado`);
    }
    return menu;
  }

  // Lista los menús de un restaurante.
  listarPorRestaurante(
    idRestaurante: number,
    incluirOcultos: boolean,
  ): Promise<Menu[]> {
    return this.menuRepository.find({
      where: {
        restaurante: { id: idRestaurante },
        ...(incluirOcultos ? {} : { disponibilidad: true }),
      },
      relations: { restaurante: true, platos: true },
    });
  }

  // Actualiza un menú.
  async actualizar(id: number, dto: ActualizarMenuDto): Promise<Menu> {
    await this.menuRepository.manager.transaction(async (manager) => {
      const menu = await manager.findOne(Menu, { where: { id } });
      if (!menu) throw new NotFoundException(`Menú con id ${id} no encontrado`);

      const { platos, ...datos } = dto;
      Object.assign(menu, datos);
      await manager.save(menu);

      if (platos !== undefined) {
        // El contrato del formulario reemplaza el conjunto completo de platos.
        await this.platoService.reemplazarEnMenu(manager, menu, platos);
      }
    });
    return this.buscarPorId(id);
  }

  // Elimina un menú.
  async eliminar(id: number): Promise<void> {
    const menu = await this.buscarPorId(id);
    await this.menuRepository.delete(menu.id);
  }
}
