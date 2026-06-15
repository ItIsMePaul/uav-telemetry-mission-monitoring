import { forwardRef, Module } from '@nestjs/common';
import { AlertsModule } from '../alerts/alerts.module';
import { DroneTypesModule } from '../drone-types/drone-types.module';
import { DronesModule } from '../drones/drones.module';
import { FleetModule } from '../fleet/fleet.module';
import { GeofencesModule } from '../geofences/geofences.module';
import { MissionsModule } from '../missions/missions.module';
import { TelemetryController } from './telemetry.controller';
import { TelemetryGateway } from './telemetry.gateway';
import { TelemetryService } from './telemetry.service';

@Module({
  imports: [
    AlertsModule,
    DroneTypesModule,
    DronesModule,
    FleetModule,
    GeofencesModule,
    forwardRef(() => MissionsModule),
  ],
  controllers: [TelemetryController],
  providers: [TelemetryGateway, TelemetryService],
  exports: [TelemetryGateway, TelemetryService],
})
export class TelemetryModule {}
