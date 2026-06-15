import { WebSocketGateway, WebSocketServer } from '@nestjs/websockets';
import { Alert, MissionStatus, DroneStatus } from '@prisma/client';
import { Server } from 'socket.io';
import { FleetSnapshotDto } from '../fleet/dto/fleet-snapshot.dto';
import { CreateTelemetryDto } from './dto/create-telemetry.dto';

@WebSocketGateway({
  cors: {
    origin: '*',
  },
})
export class TelemetryGateway {
  @WebSocketServer()
  server?: Server;

  emitTelemetryUpdate(missionId: string, droneId: string, telemetry: CreateTelemetryDto) {
    this.server?.emit('telemetry.update', {
      event: 'telemetry.update',
      missionId,
      droneId,
      telemetry,
    });
  }

  emitFleetSnapshot(snapshot: FleetSnapshotDto) {
    this.server?.emit('fleet.snapshot', {
      event: 'fleet.snapshot',
      ...snapshot,
    });
  }

  emitAlertCreated(missionId: string, droneId: string, alert: Alert) {
    this.server?.emit('alert.created', {
      event: 'alert.created',
      missionId,
      droneId,
      alert,
    });
  }

  emitAlertResolved(missionId: string, droneId: string, alert: Alert) {
    this.server?.emit('alert.resolved', {
      event: 'alert.resolved',
      missionId,
      droneId,
      alertId: alert.id,
      alert,
    });
  }

  emitDroneStatus(droneId: string, status: DroneStatus) {
    this.server?.emit('drone.status', {
      event: 'drone.status',
      droneId,
      status,
      timestamp: new Date().toISOString(),
    });
  }

  emitMissionStatus(missionId: string, droneId: string, status: MissionStatus) {
    this.server?.emit('mission.status', {
      event: 'mission.status',
      missionId,
      droneId,
      status,
      timestamp: new Date().toISOString(),
    });
  }

  emitFleetMissionStatus(fleetMissionId: string, status: MissionStatus) {
    this.server?.emit('fleet-mission.status', {
      event: 'fleet-mission.status',
      fleetMissionId,
      status,
      timestamp: new Date().toISOString(),
    });
  }
}
