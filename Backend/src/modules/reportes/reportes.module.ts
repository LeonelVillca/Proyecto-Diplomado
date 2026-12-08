import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { UsuarioRestauranteModule } from '../usuario-restaurante/usuario-restaurante.module';
import { ReportesController } from './reportes.controller';
import { ReportesService } from './reportes.service';

@Module({
  imports: [AuthModule, UsuarioRestauranteModule],
  controllers: [ReportesController],
  providers: [ReportesService],
})
export class ReportesModule {}
