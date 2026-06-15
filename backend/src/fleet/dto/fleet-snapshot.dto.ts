import { AlertSeverity, AlertType, ConnectionStatus } from '@prisma/client';

export class FleetActiveAlertDto {
  id: string;
  missionId: string;
  droneId: string;
  type: AlertType;
  severity: AlertSeverity;
  message: string;
  timestamp: Date;
  resolved: boolean;
}

export class FleetDroneStateDto {
  droneId: string;
  callsign: string;
  typeCode: string;
  missionId: string | null;
  lat: number | null;
  lon: number | null;
  altitudeM?: number | null;
  speedMps?: number | null;
  headingDeg?: number | null;
  batteryPct: number | null;
  signalQualityPct: number | null;
  connectionStatus: ConnectionStatus | null;
  alertSeverity: AlertSeverity | null;
  activeAlertTypes: AlertType[];
  lastSeenAt: string | null;
}

export class FleetSnapshotDto {
  timestamp: string;
  summary: {
    totalDrones: number;
    activeDrones: number;
    offlineDrones: number;
    activeMissions: number;
    warningAlerts: number;
    criticalAlerts: number;
    averageBatteryPct: number | null;
    averageSignalQualityPct: number | null;
  };
  drones: FleetDroneStateDto[];
  activeAlerts: FleetActiveAlertDto[];
}
