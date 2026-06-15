import { IsNotEmpty, IsOptional, IsString } from 'class-validator';

export class StartMissionDto {
  @IsString()
  @IsNotEmpty()
  missionId: string;

  @IsString()
  @IsNotEmpty()
  droneId: string;

  @IsOptional()
  @IsString()
  name?: string;

  @IsOptional()
  @IsString()
  routeName?: string;

  @IsOptional()
  @IsString()
  scenarioName?: string;
}
