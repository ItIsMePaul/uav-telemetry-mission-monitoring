import { ArrayMaxSize, ArrayMinSize, IsArray } from 'class-validator';

export class BatchTelemetryDto {
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(100)
  packets: unknown[];
}
