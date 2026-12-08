import { IsOptional, IsString, MaxLength } from 'class-validator';

export class CancelarReservaDto {
  @IsOptional()
  @IsString()
  @MaxLength(255)
  motivoCancelacion?: string;
}
