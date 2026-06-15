import { Injectable, NotFoundException } from '@nestjs/common';
import { Alert, AlertSeverity, AlertType, DroneStatus } from '@prisma/client';
import { isoNow } from '../common/utils/time.util';
import { PrismaService } from '../database/prisma.service';
import { buildActiveAlertState } from './active-alerts.util';
import { AlertCandidate } from './alert-engine.service';

const RECONCILED_ALERT_TYPES: AlertType[] = [
  AlertType.LOW_BATTERY,
  AlertType.CRITICAL_BATTERY,
  AlertType.GEOFENCE_BREACH,
  AlertType.LOST_TELEMETRY,
  AlertType.LOW_SIGNAL,
  AlertType.GPS_WEAK,
  AlertType.HIGH_TEMPERATURE,
  AlertType.DRONE_LIMIT_EXCEEDED,
];
const configuredDroneStaleMs = Number(process.env.DRONE_STALE_MS ?? 10000);
const DRONE_STALE_MS =
  Number.isFinite(configuredDroneStaleMs) && configuredDroneStaleMs > 0
    ? configuredDroneStaleMs
    : 10000;

@Injectable()
export class AlertsService {
  constructor(private readonly prisma: PrismaService) {}

  async list(query: {
    missionId?: string;
    droneId?: string;
    fleetMissionId?: string;
    type?: AlertType;
    severity?: AlertSeverity;
    resolved?: string;
    limit?: number;
    offset?: number;
  }) {
    const resolved =
      query.resolved === undefined ? undefined : query.resolved === 'true';

    const items = await this.prisma.alert.findMany({
      where: {
        missionId: query.missionId,
        droneId: query.droneId,
        type: query.type,
        severity: query.severity,
        resolved,
        mission: query.fleetMissionId
          ? {
              is: {
                fleetMissionId: query.fleetMissionId,
              },
            }
          : undefined,
      },
      orderBy: { timestamp: 'desc' },
      take: query.limit ?? 100,
      skip: query.offset ?? 0,
    });

    return { items };
  }

  async createMissingAlerts(
    missionId: string,
    droneId: string,
    timestamp: Date,
    candidates: AlertCandidate[],
  ): Promise<Alert[]> {
    const created: Alert[] = [];

    for (const candidate of candidates) {
      const existing = await this.prisma.alert.findFirst({
        where: {
          droneId,
          type: candidate.type,
          resolved: false,
        },
        orderBy: { timestamp: 'desc' },
      });

      if (existing) {
        if (
          existing.missionId !== missionId ||
          existing.severity !== candidate.severity ||
          existing.message !== candidate.message
        ) {
          await this.prisma.alert.update({
            where: { id: existing.id },
            data: {
              missionId,
              timestamp,
              severity: candidate.severity,
              message: candidate.message,
            },
          });
        }
        continue;
      }

      created.push(
        await this.prisma.alert.create({
          data: {
            missionId,
            droneId,
            timestamp,
            type: candidate.type,
            severity: candidate.severity,
            message: candidate.message,
          },
        }),
      );
    }

    return created;
  }

  async resolveInactiveAlerts(
    _missionId: string,
    droneId: string,
    candidates: AlertCandidate[],
  ): Promise<Alert[]> {
    // Active alerts mirror the latest telemetry, including battery severity
    // changes from warning to critical and back.
    const activeTypes = new Set(candidates.map((candidate) => candidate.type));
    const inactiveTypes = RECONCILED_ALERT_TYPES.filter(
      (type) => !activeTypes.has(type),
    );

    if (inactiveTypes.length === 0) {
      return [];
    }

    const alerts = await this.prisma.alert.findMany({
      where: {
        droneId,
        type: { in: inactiveTypes },
        resolved: false,
      },
    });

    if (alerts.length === 0) {
      return [];
    }

    await this.prisma.alert.updateMany({
      where: {
        id: { in: alerts.map((alert) => alert.id) },
      },
      data: {
        resolved: true,
        resolvedAt: new Date(),
      },
    });

    return alerts.map((alert) => ({
      ...alert,
      resolved: true,
      resolvedAt: new Date(),
    }));
  }

  async getActiveFleetAlerts() {
    const activeSince = new Date(Date.now() - DRONE_STALE_MS);
    const items = await this.prisma.alert.findMany({
      where: {
        resolved: false,
        drone: {
          status: DroneStatus.ACTIVE,
          lastSeenAt: {
            gte: activeSince,
          },
        },
      },
      orderBy: { timestamp: 'desc' },
    });
    const activeState = buildActiveAlertState(items);

    return {
      timestamp: isoNow(),
      count: activeState.alerts.length,
      items: activeState.alerts,
    };
  }

  async resolveOne(id: string) {
    const existing = await this.prisma.alert.findUnique({ where: { id } });

    if (!existing) {
      throw new NotFoundException(`alert not found: ${id}`);
    }

    return this.prisma.alert.update({
      where: { id },
      data: {
        resolved: true,
        resolvedAt: new Date(),
      },
    });
  }

  async resolveByDrone(droneId: string, types?: AlertType[]) {
    const result = await this.prisma.alert.updateMany({
      where: {
        droneId,
        type: types === undefined ? undefined : { in: types },
        resolved: false,
      },
      data: {
        resolved: true,
        resolvedAt: new Date(),
      },
    });

    return {
      droneId,
      resolvedCount: result.count,
    };
  }
}
