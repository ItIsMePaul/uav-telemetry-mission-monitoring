import { MissionStatus } from '@prisma/client';
import { IsEnum, IsOptional, IsString } from 'class-validator';
import { PaginationQueryDto } from '../../common/dto/pagination-query.dto';

export class ListMissionsQueryDto extends PaginationQueryDto {
  @IsOptional()
  @IsString()
  droneId?: string;

  @IsOptional()
  @IsString()
  fleetMissionId?: string;

  @IsOptional()
  @IsEnum(MissionStatus)
  status?: MissionStatus;
}
