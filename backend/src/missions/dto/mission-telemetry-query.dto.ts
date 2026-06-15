import { IsInt, IsOptional, Max, Min } from 'class-validator';

export class MissionTelemetryQueryDto {
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(5000)
  limit?: number = 500;

  @IsOptional()
  @IsInt()
  @Min(0)
  offset?: number = 0;
}
