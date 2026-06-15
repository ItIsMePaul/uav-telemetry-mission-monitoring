import { IsBoolean, IsNotEmpty, IsObject, IsOptional, IsString } from 'class-validator';

export class CreateGeofenceDto {
  @IsOptional()
  @IsString()
  @IsNotEmpty()
  id?: string;

  @IsString()
  @IsNotEmpty()
  name: string;

  @IsObject()
  polygonJson: Record<string, unknown>;

  @IsOptional()
  @IsBoolean()
  active?: boolean;
}
