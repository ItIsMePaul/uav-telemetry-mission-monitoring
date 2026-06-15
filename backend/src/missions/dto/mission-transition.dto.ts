import { IsOptional, IsString } from 'class-validator';

export class MissionTransitionDto {
  @IsOptional()
  @IsString()
  reason?: string;
}
