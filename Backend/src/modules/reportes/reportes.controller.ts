import {
  Controller,
  ForbiddenException,
  Get,
  Param,
  ParseIntPipe,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import { JwtAuthGuard } from '../auth/security/jwt-auth.guard';
import { RolesGuard } from '../../core/guards/roles.guard';
import { Roles } from '../../core/decorators/roles.decorator';
import { UsuarioRestauranteAccesoService } from '../usuario-restaurante/usuario-restaurante-acceso.service';
import { FiltrosReporteDto } from './dto/filtros-reporte.dto';
import { ReportesService } from './reportes.service';

@Controller('reportes')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('admin_restaurante')
export class ReportesController {
  constructor(
    private readonly reportesService: ReportesService,
    private readonly accesoRestaurante: UsuarioRestauranteAccesoService,
  ) {}

  @Get('restaurante/:idRestaurante')
  async obtenerReporte(
    @Param('idRestaurante', ParseIntPipe) idRestaurante: number,
    @Query() filtros: FiltrosReporteDto,
    @Req() req: { user: { id: number } },
  ) {
    const acceso = await this.accesoRestaurante.obtenerAcceso(req.user.id);
    if (
      !acceso.adminRestaurante ||
      !acceso.restaurantesAsignados.has(idRestaurante)
    ) {
      throw new ForbiddenException(
        'No puedes consultar reportes de este restaurante',
      );
    }
    return this.reportesService.obtenerReporte(idRestaurante, filtros);
  }
}
