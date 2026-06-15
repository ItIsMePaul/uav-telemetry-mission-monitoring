import { Controller, Get, Param } from '@nestjs/common';
import { DroneTypesService } from './drone-types.service';

@Controller('drone-types')
export class DroneTypesController {
  constructor(private readonly droneTypesService: DroneTypesService) {}

  @Get()
  list() {
    return this.droneTypesService.list();
  }

  @Get(':code')
  getByCode(@Param('code') code: string) {
    return this.droneTypesService.getRequired(code);
  }
}
