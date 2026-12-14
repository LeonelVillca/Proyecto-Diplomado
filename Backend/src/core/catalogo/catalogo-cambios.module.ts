import { Global, Injectable, Module } from '@nestjs/common';
import { Subject } from 'rxjs';

export type CambioCatalogo = 'perfil' | 'menu';

@Injectable()
export class CatalogoCambios {
  private readonly eventos = new Subject<CambioCatalogo>();
  readonly cambios = this.eventos.asObservable();

  async notificarTras<T>(
    tipo: CambioCatalogo,
    operacion: Promise<T>,
  ): Promise<T> {
    const resultado = await operacion;
    this.eventos.next(tipo);
    return resultado;
  }
}

@Global()
@Module({ providers: [CatalogoCambios], exports: [CatalogoCambios] })
export class CatalogoCambiosModule {}
