import { Body, Controller, Get, Param, Post } from '@nestjs/common';
import { BatchTelemetryDto } from './dto/batch-telemetry.dto';
import { CreateTelemetryDto } from './dto/create-telemetry.dto';
import { TelemetryService } from './telemetry.service';

@Controller('telemetry')
export class TelemetryController {
  constructor(private readonly telemetryService: TelemetryService) {}

  @Post()
  ingest(@Body() dto: CreateTelemetryDto) {
    return this.telemetryService.ingest(dto);
  }

  @Post('batch')
  ingestBatch(@Body() dto: BatchTelemetryDto) {
    return this.telemetryService.ingestBatch(dto.packets);
  }

  @Get('latest/:droneId')
  latest(@Param('droneId') droneId: string) {
    return this.telemetryService.getLatest(droneId);
  }
}
