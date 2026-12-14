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
  UseInterceptors,
  UploadedFile,
  BadRequestException,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { imageUploadOptions, sanitizeImage } from '../../core/security/uploads';
import { PublicImageStorageService } from '../../core/storage/public-image-storage.service';
import { JwtAuthGuard } from '../auth/security/jwt-auth.guard';
import { RolesGuard } from '../../core/guards/roles.guard';
import {
  OwnershipGuard,
  CheckOwnership,
} from '../../core/guards/ownership.guard';
import { Roles } from '../../core/decorators/roles.decorator';
import { PlatoService } from './plato.service';
import { CrearPlatoDto } from './dto/crear-plato.dto';
import { ActualizarPlatoDto } from './dto/actualizar-plato.dto';
import { Plato } from './plato.entity';
import { CatalogoCambios } from '../../core/catalogo/catalogo-cambios.module';
import { UsuarioRestauranteAccesoService } from '../usuario-restaurante/usuario-restaurante-acceso.service';

@Controller('plato')
@UseGuards(JwtAuthGuard, RolesGuard, OwnershipGuard)
export class PlatoController {
  // Recibe los servicios y repositorios que necesita esta clase.
  constructor(
    private readonly platoService: PlatoService,
    private readonly images: PublicImageStorageService,
    private readonly accesoRestaurante: UsuarioRestauranteAccesoService,
    private readonly catalogo: CatalogoCambios,
  ) {}

  // Recibe la foto de un plato.
  @Roles('admin_restaurante', 'admin_sistema')
  @Post('restaurante/:idRestaurante/foto')
  @CheckOwnership('plato')
  @UseInterceptors(FileInterceptor('file', imageUploadOptions))
  async uploadFoto(
    @UploadedFile() file: Express.Multer.File,
    @Param('idRestaurante', ParseIntPipe) idRestaurante: number,
  ): Promise<{ url: string }> {
    if (!idRestaurante)
      throw new BadRequestException('idRestaurante is required');
    if (!file) throw new BadRequestException('Se requiere una imagen');

    if (!file.mimetype.startsWith('image/')) {
      throw new BadRequestException(
        'El archivo debe ser una imagen válida (JPG/PNG/WEBP)',
      );
    }

    if (!Number.isSafeInteger(idRestaurante) || idRestaurante < 1)
      throw new BadRequestException('Restaurante inválido');
    const url = await this.images.uploadWebp(
      await sanitizeImage(file),
      idRestaurante,
      'platos',
    );
    return { url };
  }

  // Crea un plato.
  @Roles('admin_restaurante', 'admin_sistema')
  @CheckOwnership('plato')
  @Post()
  crear(@Body() dto: CrearPlatoDto): Promise<Plato> {
    return this.catalogo.notificarTras('menu', this.platoService.crear(dto));
  }

  // Lista los platos.
  @Get()
  @Header('Cache-Control', 'private, no-store')
  async listarTodos(@Req() req: { user: { id: number } }): Promise<Plato[]> {
    const acceso = await this.accesoRestaurante.obtenerAcceso(req.user.id);
    return this.platoService.listarTodos(acceso);
  }

  // Lista los platos de un menú.
  @Get('menu/:idMenu')
  @Header('Cache-Control', 'private, no-store')
  async listarPorMenu(
    @Param('idMenu', ParseIntPipe) idMenu: number,
    @Req() req: { user: { id: number } },
  ): Promise<Plato[]> {
    const acceso = await this.accesoRestaurante.obtenerAcceso(req.user.id);
    return this.platoService.listarPorMenu(idMenu, acceso);
  }

  // Busca un plato por su identificador.
  @Get(':id')
  @Header('Cache-Control', 'private, no-store')
  async buscarPorId(
    @Param('id', ParseIntPipe) id: number,
    @Req() req: { user: { id: number } },
  ): Promise<Plato> {
    const acceso = await this.accesoRestaurante.obtenerAcceso(req.user.id);
    return this.platoService.buscarPorId(id, acceso);
  }

  // Actualiza un plato.
  @Roles('admin_restaurante', 'admin_sistema')
  @CheckOwnership('plato')
  @Patch(':id')
  actualizar(
    @Param('id', ParseIntPipe) id: number,
    @Body() dto: ActualizarPlatoDto,
  ): Promise<Plato> {
    return this.catalogo.notificarTras(
      'menu',
      this.platoService.actualizar(id, dto),
    );
  }

  // Elimina un plato.
  @Roles('admin_restaurante', 'admin_sistema')
  @CheckOwnership('plato')
  @Delete(':id')
  eliminar(@Param('id', ParseIntPipe) id: number): Promise<void> {
    return this.catalogo.notificarTras('menu', this.platoService.eliminar(id));
  }
}
