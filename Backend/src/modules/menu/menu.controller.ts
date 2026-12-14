import {
  Body,
  Controller,
  Delete,
  Get,
  Header,
  Param,
  ParseIntPipe,
  Patch,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import { JwtAuthGuard } from '../auth/security/jwt-auth.guard';
import { RolesGuard } from '../../core/guards/roles.guard';
import {
  OwnershipGuard,
  CheckOwnership,
} from '../../core/guards/ownership.guard';
import { Roles } from '../../core/decorators/roles.decorator';
import { MenuService } from './menu.service';
import { CrearMenuDto } from './dto/crear-menu.dto';
import { ActualizarMenuDto } from './dto/actualizar-menu.dto';
import { CambiarDisponibilidadMenuDto } from './dto/cambiar-disponibilidad-menu.dto';
import { Menu } from './menu.entity';
import { CatalogoCambios } from '../../core/catalogo/catalogo-cambios.module';
import { UsuarioRestauranteAccesoService } from '../usuario-restaurante/usuario-restaurante-acceso.service';

@Controller('menu')
@UseGuards(JwtAuthGuard, RolesGuard, OwnershipGuard)
export class MenuController {
  // Recibe los servicios y repositorios que necesita esta clase.
  constructor(
    private readonly menuService: MenuService,
    private readonly accesoRestaurante: UsuarioRestauranteAccesoService,
    private readonly catalogo: CatalogoCambios,
  ) {}

  // Crea un menú.
  @Roles('admin_restaurante', 'admin_sistema')
  @CheckOwnership('menu')
  @Post()
  crear(@Body() dto: CrearMenuDto): Promise<Menu> {
    return this.catalogo.notificarTras('menu', this.menuService.crear(dto));
  }

  // Lista los menús.
  @Get()
  @Header('Cache-Control', 'private, no-store')
  async listarTodos(@Req() req: { user: { id: number } }): Promise<Menu[]> {
    const acceso = await this.accesoRestaurante.obtenerAcceso(req.user.id);
    return this.menuService.listarTodos(acceso);
  }

  // Lista los menús de un restaurante.
  @Get('restaurante/:idRestaurante')
  @Header('Cache-Control', 'private, no-store')
  async listarPorRestaurante(
    @Param('idRestaurante', ParseIntPipe) idRestaurante: number,
    @Req() req: { user: { id: number } },
  ): Promise<Menu[]> {
    const acceso = await this.accesoRestaurante.obtenerAcceso(req.user.id);
    return this.menuService.listarPorRestaurante(
      idRestaurante,
      this.accesoRestaurante.puedeAdministrar(acceso, idRestaurante),
    );
  }

  // Busca un menú por su identificador.
  @Get(':id')
  @Header('Cache-Control', 'private, no-store')
  async buscarPorId(
    @Param('id', ParseIntPipe) id: number,
    @Req() req: { user: { id: number } },
  ): Promise<Menu> {
    const acceso = await this.accesoRestaurante.obtenerAcceso(req.user.id);
    return this.menuService.buscarPorId(id, acceso);
  }

  // Actualiza un menú.
  @Roles('admin_restaurante', 'admin_sistema')
  @CheckOwnership('menu')
  @Patch(':id')
  actualizar(
    @Param('id', ParseIntPipe) id: number,
    @Body() dto: ActualizarMenuDto,
  ): Promise<Menu> {
    return this.catalogo.notificarTras(
      'menu',
      this.menuService.actualizar(id, dto),
    );
  }

  // Cambia la disponibilidad de un menú.
  @Roles('admin_restaurante', 'admin_sistema')
  @CheckOwnership('menu')
  @Patch(':id/disponibilidad')
  async cambiarDisponibilidad(
    @Param('id', ParseIntPipe) id: number,
    @Body() dto: CambiarDisponibilidadMenuDto,
  ): Promise<Menu> {
    return this.actualizar(id, { disponibilidad: dto.disponibilidad });
  }

  // Elimina un menú.
  @Roles('admin_restaurante', 'admin_sistema')
  @CheckOwnership('menu')
  @Delete(':id')
  eliminar(@Param('id', ParseIntPipe) id: number): Promise<void> {
    return this.catalogo.notificarTras('menu', this.menuService.eliminar(id));
  }
}
