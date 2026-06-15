import { Controller, Get } from '@nestjs/common';
import { FleetService } from './fleet.service';

@Controller('fleet')
export class FleetController {
  constructor(private readonly fleetService: FleetService) {}

  @Get('active')
  active() {
    return this.fleetService.getActiveFleet();
  }

  @Get('summary')
  summary() {
    return this.fleetService.getSummary();
  }

  @Get('map-state')
  mapState() {
    return this.fleetService.getMapState();
  }
}
