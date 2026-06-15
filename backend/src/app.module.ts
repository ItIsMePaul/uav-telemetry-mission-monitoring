import { Module } from '@nestjs/common';
import { AlertsModule } from './alerts/alerts.module';
import { DatabaseModule } from './database/database.module';
import { DroneTypesModule } from './drone-types/drone-types.module';
import { DronesModule } from './drones/drones.module';
import { FleetModule } from './fleet/fleet.module';
import { GeofencesModule } from './geofences/geofences.module';
import { HealthModule } from './health/health.module';
import { MissionsModule } from './missions/missions.module';
import { TelemetryModule } from './telemetry/telemetry.module';

@Module({
  imports: [
    DatabaseModule,
    HealthModule,
    DroneTypesModule,
    DronesModule,
    MissionsModule,
    FleetModule,
    AlertsModule,
    GeofencesModule,
    TelemetryModule,
  ],
})
export class AppModule {}
