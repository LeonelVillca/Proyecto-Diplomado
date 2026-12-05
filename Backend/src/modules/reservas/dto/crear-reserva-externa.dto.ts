import {
  IsDateString,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  Matches,
  MaxLength,
  Min,
} from 'class-validator';

export class CrearReservaExternaDto {
  @IsInt()
  @Min(1)
  idMesa: number;

  @IsDateString()
  @Matches(/^\d{4}-\d{2}-\d{2}$/)
  fecha: string;

  @IsString()
  @Matches(/^([0-1]?[0-9]|2[0-3]):[0-5][0-9](:[0-5][0-9])?$/)
  hora: string;

  @IsInt()
  @Min(1)
  numeroPersonas: number;

  @IsIn(['telefono', 'whatsapp', 'presencial'])
  origen: 'telefono' | 'whatsapp' | 'presencial';

  @IsString()
  @MaxLength(150)
  @Matches(/\S/)
  nombreContacto: string;

  @IsOptional()
  @IsString()
  @MaxLength(30)
  @Matches(/\S/)
  telefonoContacto?: string;

  @IsOptional()
  @IsString()
  @MaxLength(255)
  comentarios?: string;
}
