import { Module } from '@nestjs/common';
import { DroneTypesModule } from '../drone-types/drone-types.module';
import { DronesController } from './drones.controller';
import { DronesService } from './drones.service';

@Module({
  imports: [DroneTypesModule],
  controllers: [DronesController],
  providers: [DronesService],
  exports: [DronesService],
})
export class DronesModule {}
