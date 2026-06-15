import { Body, Controller, Get, Param, Post, Query } from '@nestjs/common';
import { PaginationQueryDto } from '../common/dto/pagination-query.dto';
import { CreateDroneDto } from './dto/create-drone.dto';
import { DronesService } from './drones.service';

@Controller('drones')
export class DronesController {
  constructor(private readonly dronesService: DronesService) {}

  @Post()
  create(@Body() dto: CreateDroneDto) {
    return this.dronesService.create(dto);
  }

  @Get()
  list() {
    return this.dronesService.list();
  }

  @Get(':id/history')
  history(
    @Param('id') id: string,
    @Query() query: PaginationQueryDto,
  ) {
    return this.dronesService.getHistory(id, {
      limit: query.limit ?? 100,
      offset: query.offset ?? 0,
    });
  }
}
