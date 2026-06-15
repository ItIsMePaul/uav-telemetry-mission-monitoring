import { AlertType } from '@prisma/client';
import { IsArray, IsEnum, IsOptional } from 'class-validator';

export class ResolveByDroneDto {
  @IsOptional()
  @IsArray()
  @IsEnum(AlertType, { each: true })
  types?: AlertType[];
}
