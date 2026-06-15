import { Body, Controller, Get, Post } from '@nestjs/common';
import { CreateGeofenceDto } from './dto/create-geofence.dto';
import { GeofencesService } from './geofences.service';

@Controller('geofences')
export class GeofencesController {
  constructor(private readonly geofencesService: GeofencesService) {}

  @Post()
  create(@Body() dto: CreateGeofenceDto) {
    return this.geofencesService.create(dto);
  }

  @Get()
  list() {
    return this.geofencesService.list();
  }
}
