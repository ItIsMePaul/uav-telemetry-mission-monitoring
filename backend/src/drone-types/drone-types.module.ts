import { Module } from '@nestjs/common';
import { DroneTypesController } from './drone-types.controller';
import { DroneTypesService } from './drone-types.service';

@Module({
  controllers: [DroneTypesController],
  providers: [DroneTypesService],
  exports: [DroneTypesService],
})
export class DroneTypesModule {}
