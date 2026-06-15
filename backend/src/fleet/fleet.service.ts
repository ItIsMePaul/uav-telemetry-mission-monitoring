import { Injectable } from '@nestjs/common';
import { Alert, ConnectionStatus, DroneStatus, MissionStatus } from '@prisma/client';
import { buildActiveAlertState } from '../alerts/active-alerts.util';
import { average } from '../common/utils/math.util';
import { isoNow } from '../common/utils/time.util';
import { PrismaService } from '../database/prisma.service';
import { FleetSnapshotDto } from './dto/fleet-snapshot.dto';

const configuredDroneStaleMs = Number(process.env.DRONE_STALE_MS ?? 10000);
const DRONE_STALE_MS =
  Number.isFinite(configuredDroneStaleMs) && configuredDroneStaleMs > 0
    ? configuredDroneStaleMs
    : 10000;

@Injectable()
export class FleetService {
  constructor(private readonly prisma: PrismaService) {}

  async getActiveFleet() {
    const drones = await this.prisma.drone.findMany({
      where: {
        status: {
          in: [DroneStatus.ACTIVE, DroneStatus.OFFLINE],
        },
      },
      include: {
        alerts: {
          where: { resolved: false },
          orderBy: { timestamp: 'desc' },
        },
        telemetry: {
          orderBy: { timestamp: 'desc' },
          take: 1,
        },
        missions: {
          where: { status: MissionStatus.RUNNING },
          take: 1,
        },
      },
      orderBy: { id: 'asc' },
    });
    const liveDrones = drones.filter((drone) => this.effectiveStatus(drone) === DroneStatus.ACTIVE);
    const liveDroneIds = liveDrones.map((drone) => drone.id);
    const alertState = buildActiveAlertState(
      drones.flatMap((drone) => drone.alerts),
      liveDroneIds,
    );

    return {
      timestamp: isoNow(),
      activeDroneCount: liveDrones.length,
      warningCount: alertState.warningAlerts,
      criticalCount: alertState.criticalAlerts,
      items: drones.map((drone) => {
        const latest = drone.telemetry[0];
        const status = this.effectiveStatus(drone);
        const connectionStatus = this.effectiveConnectionStatus(drone);
        const activeAlerts = alertState.alertsByDroneId.get(drone.id) ?? [];
        return {
          droneId: drone.id,
          callsign: drone.callsign,
          typeCode: drone.typeCode,
          status,
          lastSeenAt: drone.lastSeenAt?.toISOString() ?? null,
          latestTelemetry: latest
            ? {
                missionId: latest.missionId,
                lat: latest.lat,
                lon: latest.lon,
                altitudeM: latest.altitudeM,
                speedMps: latest.speedMps,
                headingDeg: latest.headingDeg,
                batteryPct: latest.batteryPct,
                signalQualityPct: latest.signalQualityPct,
                connectionStatus,
                gpsFixType: latest.gpsFixType,
              }
            : null,
          activeAlerts: status === DroneStatus.ACTIVE ? activeAlerts.map((alert) => ({
            id: alert.id,
            type: alert.type,
            severity: alert.severity,
            message: alert.message,
          })) : [],
        };
      }),
    };
  }

  async getSummary() {
    const [drones, activeMissions] = await Promise.all([
      this.prisma.drone.findMany(),
      this.prisma.mission.count({ where: { status: MissionStatus.RUNNING } }),
    ]);

    const effectiveStatuses = drones.map((drone) => this.effectiveStatus(drone));
    const liveDroneIds = drones
      .filter((drone) => this.effectiveStatus(drone) === DroneStatus.ACTIVE)
      .map((drone) => drone.id);
    const activeAlerts = liveDroneIds.length === 0
      ? []
      : await this.prisma.alert.findMany({
          where: {
            resolved: false,
            droneId: {
              in: liveDroneIds,
            },
          },
        });
    const alertState = buildActiveAlertState(activeAlerts, liveDroneIds);

    return {
      timestamp: isoNow(),
      totalDrones: drones.length,
      activeDrones: effectiveStatuses.filter((status) => status === DroneStatus.ACTIVE).length,
      offlineDrones: effectiveStatuses.filter((status) => status === DroneStatus.OFFLINE).length,
      activeMissions,
      warningAlerts: alertState.warningAlerts,
      criticalAlerts: alertState.criticalAlerts,
      averageBatteryPct: average(drones.map((drone) => drone.lastBatteryPct)),
      averageSignalQualityPct: average(drones.map((drone) => drone.lastSignalQualityPct)),
    };
  }

  async getMapState() {
    const drones = await this.prisma.drone.findMany({
      where: {
        lastLat: { not: null },
        lastLon: { not: null },
      },
      include: {
        alerts: { where: { resolved: false } },
        telemetry: {
          orderBy: { timestamp: 'desc' },
          take: 1,
        },
        missions: {
          where: { status: MissionStatus.RUNNING },
          take: 1,
        },
      },
      orderBy: { id: 'asc' },
    });
    const liveDroneIds = drones
      .filter((drone) => this.effectiveStatus(drone) === DroneStatus.ACTIVE)
      .map((drone) => drone.id);
    const alertState = buildActiveAlertState(
      drones.flatMap((drone) => drone.alerts),
      liveDroneIds,
    );

    return {
      timestamp: isoNow(),
      drones: drones.map((drone) => {
        const latest = drone.telemetry[0];
        const activeAlertTypes = alertState.activeAlertTypesByDroneId.get(drone.id) ?? [];
        const connectionStatus = this.effectiveConnectionStatus(drone);
        return {
          droneId: drone.id,
          callsign: drone.callsign,
          typeCode: drone.typeCode,
          missionId: latest?.missionId ?? drone.missions[0]?.id ?? null,
          lat: drone.lastLat,
          lon: drone.lastLon,
          headingDeg: latest?.headingDeg ?? null,
          altitudeM: latest?.altitudeM ?? null,
          speedMps: latest?.speedMps ?? null,
          batteryPct: drone.lastBatteryPct,
          signalQualityPct: drone.lastSignalQualityPct,
          connectionStatus,
          alertSeverity: alertState.alertSeverityByDroneId.get(drone.id) ?? null,
          activeAlertTypes,
          lastSeenAt: drone.lastSeenAt?.toISOString() ?? null,
        };
      }),
    };
  }

  async buildSnapshot(): Promise<FleetSnapshotDto> {
    const [summary, mapState, activeAlerts] = await Promise.all([
      this.getSummary(),
      this.getMapState(),
      this.getActiveFleetAlertRows(),
    ]);
    const { timestamp: _summaryTimestamp, ...summaryFields } = summary;

    return {
      timestamp: isoNow(),
      summary: summaryFields,
      drones: mapState.drones.map((drone) => ({
        ...drone,
      })),
      activeAlerts,
    };
  }

  private async getActiveFleetAlertRows(): Promise<Alert[]> {
    const liveDroneIds = await this.getLiveDroneIds();

    if (liveDroneIds.length === 0) {
      return [];
    }

    const alerts = await this.prisma.alert.findMany({
      where: {
        resolved: false,
        droneId: {
          in: liveDroneIds,
        },
      },
      orderBy: { timestamp: 'desc' },
    });

    return buildActiveAlertState(alerts, liveDroneIds).alerts;
  }

  private async getLiveDroneIds(): Promise<string[]> {
    const drones = await this.prisma.drone.findMany({
      select: {
        id: true,
        status: true,
        lastSeenAt: true,
      },
    });

    return drones
      .filter((drone) => this.effectiveStatus(drone) === DroneStatus.ACTIVE)
      .map((drone) => drone.id);
  }

  private effectiveStatus(drone: { status: DroneStatus; lastSeenAt: Date | null }) {
    if (this.isStale(drone.lastSeenAt)) {
      return DroneStatus.OFFLINE;
    }

    return drone.status;
  }

  private effectiveConnectionStatus(drone: { lastConnectionStatus: ConnectionStatus | null; lastSeenAt: Date | null }) {
    if (this.isStale(drone.lastSeenAt)) {
      return ConnectionStatus.LOST;
    }

    return drone.lastConnectionStatus;
  }

  private isStale(lastSeenAt: Date | null) {
    if (lastSeenAt === null) {
      return true;
    }

    return Date.now() - lastSeenAt.getTime() > DRONE_STALE_MS;
  }
}
