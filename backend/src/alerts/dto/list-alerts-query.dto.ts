import { AlertSeverity, AlertType } from '@prisma/client';
import { IsEnum, IsIn, IsOptional, IsString } from 'class-validator';
import { PaginationQueryDto } from '../../common/dto/pagination-query.dto';

export class ListAlertsQueryDto extends PaginationQueryDto {
  @IsOptional()
  @IsString()
  missionId?: string;

  @IsOptional()
  @IsString()
  droneId?: string;

  @IsOptional()
  @IsString()
  fleetMissionId?: string;

  @IsOptional()
  @IsEnum(AlertType)
  type?: AlertType;

  @IsOptional()
  @IsEnum(AlertSeverity)
  severity?: AlertSeverity;

  @IsOptional()
  @IsIn(['true', 'false'])
  resolved?: string;
}
