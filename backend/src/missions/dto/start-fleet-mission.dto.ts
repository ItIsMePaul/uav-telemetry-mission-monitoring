import { Type } from 'class-transformer';
import { ArrayMinSize, IsArray, IsNotEmpty, IsOptional, IsString, ValidateNested } from 'class-validator';

class FleetMissionDroneDto {
  @IsString()
  @IsNotEmpty()
  missionId: string;

  @IsString()
  @IsNotEmpty()
  droneId: string;

  @IsOptional()
  @IsString()
  scenarioName?: string;
}

export class StartFleetMissionDto {
  @IsString()
  @IsNotEmpty()
  fleetMissionId: string;

  @IsString()
  @IsNotEmpty()
  name: string;

  @IsArray()
  @ArrayMinSize(1)
  @ValidateNested({ each: true })
  @Type(() => FleetMissionDroneDto)
  drones: FleetMissionDroneDto[];
}
