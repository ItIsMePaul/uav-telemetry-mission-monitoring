import { Body, Controller, Get, Param, Post, Query } from '@nestjs/common';
import { ListAlertsQueryDto } from './dto/list-alerts-query.dto';
import { ResolveByDroneDto } from './dto/resolve-by-drone.dto';
import { AlertsService } from './alerts.service';

@Controller()
export class AlertsController {
  constructor(private readonly alertsService: AlertsService) {}

  @Get('alerts')
  list(@Query() query: ListAlertsQueryDto) {
    return this.alertsService.list(query);
  }

  @Get('fleet/alerts/active')
  activeFleetAlerts() {
    return this.alertsService.getActiveFleetAlerts();
  }

  @Post('alerts/:id/resolve')
  resolveOne(@Param('id') id: string) {
    return this.alertsService.resolveOne(id);
  }

  @Post('alerts/resolve-by-drone/:droneId')
  resolveByDrone(@Param('droneId') droneId: string, @Body() dto: ResolveByDroneDto) {
    return this.alertsService.resolveByDrone(droneId, dto.types);
  }
}
