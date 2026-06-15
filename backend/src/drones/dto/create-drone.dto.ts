import { IsNotEmpty, IsOptional, IsString } from 'class-validator';

export class CreateDroneDto {
  @IsString()
  @IsNotEmpty()
  id: string;

  @IsString()
  @IsNotEmpty()
  callsign: string;

  @IsOptional()
  @IsString()
  model?: string;

  @IsString()
  @IsNotEmpty()
  typeCode: string;
}
