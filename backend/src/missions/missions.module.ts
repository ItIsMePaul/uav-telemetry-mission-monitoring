import { forwardRef, Module } from '@nestjs/common';
import { DronesModule } from '../drones/drones.module';
import { FleetModule } from '../fleet/fleet.module';
import { TelemetryModule } from '../telemetry/telemetry.module';
import { MissionsController } from './missions.controller';
import { MissionsService } from './missions.service';

@Module({
  imports: [DronesModule, FleetModule, forwardRef(() => TelemetryModule)],
  controllers: [MissionsController],
  providers: [MissionsService],
  exports: [MissionsService],
})
export class MissionsModule {}
