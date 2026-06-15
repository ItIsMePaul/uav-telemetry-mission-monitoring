import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import {
  ConnectionStatus,
  DroneStatus,
  FleetMission,
  Mission,
  MissionStatus,
  Prisma,
  TelemetryPoint,
} from '@prisma/client';
import { PrismaService } from '../database/prisma.service';
import { DronesService } from '../drones/drones.service';
import { FleetService } from '../fleet/fleet.service';
import { TelemetryGateway } from '../telemetry/telemetry.gateway';
import { MissionTransitionDto } from './dto/mission-transition.dto';
import { StartFleetMissionDto } from './dto/start-fleet-mission.dto';
import { StartMissionDto } from './dto/start-mission.dto';
import {
  canTransitionMissionStatus,
  deriveFleetTerminalStatus,
  isTerminalMissionStatus,
} from './mission-lifecycle.util';

type PrismaWriteClient = PrismaService | Prisma.TransactionClient;

type MissionTransitionResult = {
  mission: Mission;
  changed: boolean;
};

type FleetMissionTransitionResult = {
  fleetMission: FleetMission;
  changed: boolean;
};

@Injectable()
export class MissionsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly dronesService: DronesService,
    private readonly fleetService: FleetService,
    private readonly gateway: TelemetryGateway,
  ) {}

  async startMission(dto: StartMissionDto) {
    await this.dronesService.ensureForTelemetry(dto.droneId);

    const result = await this.prisma.$transaction(async (tx) => {
      const existing = await tx.mission.findUnique({
        where: { id: dto.missionId },
      });
      const now = new Date();

      if (existing) {
        this.assertMissionBelongsToDrone(existing, dto.droneId);
        this.assertCanStart(existing.status, `mission ${existing.id}`);

        const statusChanged = existing.status !== MissionStatus.RUNNING;
        const mission = await tx.mission.update({
          where: { id: existing.id },
          data: {
            droneId: dto.droneId,
            name: dto.name ?? existing.name ?? dto.missionId,
            routeName: dto.routeName,
            scenarioName: dto.scenarioName,
            status: MissionStatus.RUNNING,
            startTime: existing.startTime ?? now,
          },
        });

        return { mission, changed: statusChanged };
      }

      const mission = await tx.mission.create({
        data: {
          id: dto.missionId,
          droneId: dto.droneId,
          name: dto.name ?? dto.missionId,
          routeName: dto.routeName,
          scenarioName: dto.scenarioName,
          status: MissionStatus.RUNNING,
          startTime: now,
        },
      });

      return { mission, changed: true };
    });

    this.emitMissionStatusIfChanged(result);
    return result.mission;
  }

  async ensureForTelemetry(missionId: string, droneId: string, timestamp: Date) {
    await this.dronesService.ensureForTelemetry(droneId);
    const result = await this.prisma.$transaction(async (tx) => {
      const existing = await tx.mission.findUnique({
        where: { id: missionId },
      });

      if (existing) {
        this.assertMissionBelongsToDrone(existing, droneId);

        if (isTerminalMissionStatus(existing.status)) {
          throw new ConflictException(
            `mission ${missionId} is ${existing.status} and cannot accept telemetry`,
          );
        }

        if (existing.status === MissionStatus.RUNNING) {
          return { mission: existing, changed: false };
        }

        if (existing.status !== MissionStatus.CREATED) {
          throw new ConflictException(
            `mission ${missionId} cannot accept telemetry while ${existing.status}`,
          );
        }

        const mission = await tx.mission.update({
          where: { id: missionId },
          data: {
            status: MissionStatus.RUNNING,
            startTime: existing.startTime ?? timestamp,
          },
        });

        return { mission, changed: true };
      }

      // Telemetry can arrive before the UI starts a mission; create the shell
      // once and leave existing start times alone.
      const mission = await tx.mission.create({
        data: {
          id: missionId,
          droneId,
          name: missionId,
          status: MissionStatus.RUNNING,
          startTime: timestamp,
        },
      });

      return { mission, changed: true };
    });

    this.emitMissionStatusIfChanged(result);
    return result.mission;
  }

  async completeMission(id: string, _dto?: MissionTransitionDto) {
    return this.transitionMission(id, MissionStatus.COMPLETED);
  }

  async abortMission(id: string, _dto?: MissionTransitionDto) {
    return this.transitionMission(id, MissionStatus.ABORTED);
  }

  async failMission(id: string, _dto?: MissionTransitionDto) {
    return this.transitionMission(id, MissionStatus.FAILED);
  }

  async completeFleetMission(id: string, _dto?: MissionTransitionDto) {
    return this.transitionFleetMission(id, MissionStatus.COMPLETED);
  }

  async abortFleetMission(id: string, _dto?: MissionTransitionDto) {
    return this.transitionFleetMission(id, MissionStatus.ABORTED);
  }

  async failFleetMission(id: string, _dto?: MissionTransitionDto) {
    return this.transitionFleetMission(id, MissionStatus.FAILED);
  }

  async incrementAlertCount(missionId: string, amount: number) {
    if (amount <= 0) {
      return;
    }

    // Count only new alerts; unresolved duplicates are handled upstream.
    await this.prisma.mission.update({
      where: { id: missionId },
      data: {
        alertCount: { increment: amount },
      },
    });
  }

  async startFleetMission(dto: StartFleetMissionDto) {
    for (const drone of dto.drones) {
      await this.dronesService.ensureForTelemetry(drone.droneId);
    }

    const result = await this.prisma.$transaction(async (tx) => {
      const now = new Date();
      const existingFleetMission = await tx.fleetMission.findUnique({
        where: { id: dto.fleetMissionId },
      });

      let fleetMission: FleetMission;
      let fleetMissionChanged = false;

      if (existingFleetMission) {
        this.assertCanStart(
          existingFleetMission.status,
          `fleet mission ${existingFleetMission.id}`,
        );
        fleetMissionChanged =
          existingFleetMission.status !== MissionStatus.RUNNING;
        fleetMission = await tx.fleetMission.update({
          where: { id: existingFleetMission.id },
          data: {
            name: dto.name,
            status: MissionStatus.RUNNING,
            startTime: existingFleetMission.startTime ?? now,
          },
        });
      } else {
        fleetMission = await tx.fleetMission.create({
          data: {
            id: dto.fleetMissionId,
            name: dto.name,
            status: MissionStatus.RUNNING,
            startTime: now,
          },
        });
        fleetMissionChanged = true;
      }

      const missions: Mission[] = [];
      const changedMissions: Mission[] = [];

      for (const drone of dto.drones) {
        const existing = await tx.mission.findUnique({
          where: { id: drone.missionId },
        });

        if (existing) {
          this.assertMissionBelongsToDrone(existing, drone.droneId);
          if (
            existing.fleetMissionId !== null &&
            existing.fleetMissionId !== fleetMission.id
          ) {
            throw new ConflictException(
              `mission ${existing.id} already belongs to fleet mission ${existing.fleetMissionId}`,
            );
          }
          this.assertCanStart(existing.status, `mission ${existing.id}`);

          const statusChanged = existing.status !== MissionStatus.RUNNING;
          const mission = await tx.mission.update({
            where: { id: existing.id },
            data: {
              fleetMissionId: fleetMission.id,
              droneId: drone.droneId,
              scenarioName: drone.scenarioName,
              status: MissionStatus.RUNNING,
              startTime: existing.startTime ?? now,
            },
          });
          missions.push(mission);
          if (statusChanged) {
            changedMissions.push(mission);
          }
          continue;
        }

        const mission = await tx.mission.create({
          data: {
            id: drone.missionId,
            fleetMissionId: fleetMission.id,
            droneId: drone.droneId,
            name: drone.missionId,
            scenarioName: drone.scenarioName,
            status: MissionStatus.RUNNING,
            startTime: now,
          },
        });
        missions.push(mission);
        changedMissions.push(mission);
      }

      return {
        fleetMission,
        fleetMissionChanged,
        missions,
        changedMissions,
      };
    });

    if (result.fleetMissionChanged) {
      this.gateway.emitFleetMissionStatus(
        result.fleetMission.id,
        result.fleetMission.status,
      );
    }
    for (const mission of result.changedMissions) {
      this.gateway.emitMissionStatus(
        mission.id,
        mission.droneId,
        mission.status,
      );
    }

    return {
      id: result.fleetMission.id,
      name: result.fleetMission.name,
      status: result.fleetMission.status,
      startTime: result.fleetMission.startTime,
      endTime: result.fleetMission.endTime,
      missions: result.missions,
    };
  }

  async listMissions(query: {
    droneId?: string;
    fleetMissionId?: string;
    status?: MissionStatus;
    limit?: number;
    offset?: number;
  }) {
    const items = await this.prisma.mission.findMany({
      where: {
        droneId: query.droneId,
        fleetMissionId: query.fleetMissionId,
        status: query.status,
      },
      orderBy: { startTime: 'desc' },
      take: query.limit ?? 100,
      skip: query.offset ?? 0,
    });

    return { items };
  }

  async getMission(id: string) {
    const mission = await this.prisma.mission.findUnique({
      where: { id },
      include: { drone: true, alerts: true },
    });

    if (!mission) {
      throw new NotFoundException(`mission not found: ${id}`);
    }

    return mission;
  }

  async getMissionTelemetry(id: string, limit: number, offset: number) {
    const points = await this.prisma.telemetryPoint.findMany({
      where: { missionId: id },
      orderBy: { timestamp: 'asc' },
      take: limit,
      skip: offset,
    });

    return {
      missionId: id,
      count: points.length,
      points: points.map(toContractTelemetry),
    };
  }

  async getFleetMission(id: string) {
    const fleetMission = await this.prisma.fleetMission.findUnique({
      where: { id },
      include: {
        missions: {
          include: {
            drone: true,
          },
        },
      },
    });

    if (!fleetMission) {
      throw new NotFoundException(`fleet mission not found: ${id}`);
    }

    return fleetMission;
  }

  async getFleetMissionTelemetry(id: string) {
    const missions = await this.prisma.mission.findMany({
      where: { fleetMissionId: id },
      include: {
        telemetry: {
          orderBy: { timestamp: 'asc' },
        },
      },
    });

    return {
      fleetMissionId: id,
      drones: Object.fromEntries(
        missions.map((mission) => [
          mission.droneId,
          mission.telemetry.map(toContractTelemetry),
        ]),
      ),
    };
  }

  private async transitionMission(
    id: string,
    targetStatus: MissionStatus,
  ) {
    const result = await this.prisma.$transaction(async (tx) => {
      const missionResult = await this.transitionMissionInTransaction(
        tx,
        id,
        targetStatus,
        new Date(),
      );
      const fleetMissionResult = missionResult.mission.fleetMissionId
        ? await this.deriveFleetMissionStatusInTransaction(
            tx,
            missionResult.mission.fleetMissionId,
            new Date(),
          )
        : null;

      return { missionResult, fleetMissionResult };
    });

    this.emitMissionStatusIfChanged(result.missionResult);
    this.emitFleetMissionStatusIfChanged(result.fleetMissionResult);
    await this.markIdleDronesOffline([result.missionResult.mission.droneId]);
    await this.emitFleetSnapshot();

    return result.missionResult.mission;
  }

  private async transitionFleetMission(
    id: string,
    targetStatus: MissionStatus,
  ) {
    const result = await this.prisma.$transaction(async (tx) => {
      const parent = await tx.fleetMission.findUnique({
        where: { id },
        include: { missions: true },
      });

      if (!parent) {
        throw new NotFoundException(`fleet mission not found: ${id}`);
      }

      if (parent.status === targetStatus && isTerminalMissionStatus(parent.status)) {
        return {
          fleetMissionResult: {
            fleetMission: parent,
            changed: false,
          },
          changedMissions: [],
          droneIds: parent.missions.map((mission) => mission.droneId),
        };
      }

      this.assertCanTransition(parent.status, targetStatus, `fleet mission ${id}`);
      const now = new Date();
      const fleetMission = await tx.fleetMission.update({
        where: { id },
        data: {
          status: targetStatus,
          endTime: now,
          startTime: parent.startTime ?? now,
        },
      });
      const changedMissions: Mission[] = [];

      for (const child of parent.missions) {
        if (isTerminalMissionStatus(child.status)) {
          continue;
        }
        this.assertCanTransition(child.status, targetStatus, `mission ${child.id}`);
        const mission = await tx.mission.update({
          where: { id: child.id },
          data: {
            status: targetStatus,
            endTime: now,
            startTime: child.startTime ?? now,
          },
        });
        changedMissions.push(mission);
      }

      return {
        fleetMissionResult: {
          fleetMission,
          changed: parent.status !== targetStatus,
        },
        changedMissions,
        droneIds: parent.missions.map((mission) => mission.droneId),
      };
    });

    this.emitFleetMissionStatusIfChanged(result.fleetMissionResult);
    for (const mission of result.changedMissions) {
      this.gateway.emitMissionStatus(
        mission.id,
        mission.droneId,
        mission.status,
      );
    }
    await this.markIdleDronesOffline(result.droneIds);
    await this.emitFleetSnapshot();

    return result.fleetMissionResult.fleetMission;
  }

  private async transitionMissionInTransaction(
    tx: PrismaWriteClient,
    id: string,
    targetStatus: MissionStatus,
    timestamp: Date,
  ): Promise<MissionTransitionResult> {
    const mission = await tx.mission.findUnique({ where: { id } });

    if (!mission) {
      throw new NotFoundException(`mission not found: ${id}`);
    }

    if (mission.status === targetStatus) {
      return { mission, changed: false };
    }

    this.assertCanTransition(mission.status, targetStatus, `mission ${id}`);

    const updated = await tx.mission.update({
      where: { id },
      data: {
        status: targetStatus,
        endTime: isTerminalMissionStatus(targetStatus) ? timestamp : undefined,
        startTime: mission.startTime ?? timestamp,
      },
    });

    return { mission: updated, changed: true };
  }

  private async deriveFleetMissionStatusInTransaction(
    tx: PrismaWriteClient,
    fleetMissionId: string,
    timestamp: Date,
  ): Promise<FleetMissionTransitionResult | null> {
    const [fleetMission, childMissions] = await Promise.all([
      tx.fleetMission.findUnique({ where: { id: fleetMissionId } }),
      tx.mission.findMany({ where: { fleetMissionId } }),
    ]);

    if (!fleetMission || isTerminalMissionStatus(fleetMission.status)) {
      return null;
    }

    const targetStatus = deriveFleetTerminalStatus(
      childMissions.map((mission) => mission.status),
    );

    if (targetStatus === null) {
      return null;
    }

    const updated = await tx.fleetMission.update({
      where: { id: fleetMissionId },
      data: {
        status: targetStatus,
        endTime: timestamp,
        startTime: fleetMission.startTime ?? timestamp,
      },
    });

    return {
      fleetMission: updated,
      changed: fleetMission.status !== targetStatus,
    };
  }

  private assertMissionBelongsToDrone(
    mission: Pick<Mission, 'id' | 'droneId'>,
    droneId: string,
  ) {
    if (mission.droneId !== droneId) {
      throw new ConflictException(
        `mission ${mission.id} already belongs to drone ${mission.droneId}`,
      );
    }
  }

  private assertCanStart(status: MissionStatus, label: string) {
    if (status === MissionStatus.RUNNING || status === MissionStatus.CREATED) {
      return;
    }

    throw new ConflictException(`${label} is ${status} and cannot be started`);
  }

  private assertCanTransition(
    current: MissionStatus,
    target: MissionStatus,
    label: string,
  ) {
    if (canTransitionMissionStatus(current, target)) {
      return;
    }

    throw new ConflictException(
      `${label} cannot transition from ${current} to ${target}`,
    );
  }

  private emitMissionStatusIfChanged(result: MissionTransitionResult) {
    if (!result.changed) {
      return;
    }

    this.gateway.emitMissionStatus(
      result.mission.id,
      result.mission.droneId,
      result.mission.status,
    );
  }

  private emitFleetMissionStatusIfChanged(
    result: FleetMissionTransitionResult | null,
  ) {
    if (result === null || !result.changed) {
      return;
    }

    this.gateway.emitFleetMissionStatus(
      result.fleetMission.id,
      result.fleetMission.status,
    );
  }

  private async markIdleDronesOffline(droneIds: string[]) {
    const uniqueDroneIds = [...new Set(droneIds)];

    for (const droneId of uniqueDroneIds) {
      const runningMissionCount = await this.prisma.mission.count({
        where: {
          droneId,
          status: MissionStatus.RUNNING,
        },
      });

      if (runningMissionCount > 0) {
        continue;
      }

      const drone = await this.prisma.drone.findUnique({
        where: { id: droneId },
        select: {
          status: true,
          lastConnectionStatus: true,
        },
      });

      if (!drone) {
        continue;
      }

      if (
        drone.status === DroneStatus.OFFLINE &&
        drone.lastConnectionStatus === ConnectionStatus.LOST
      ) {
        continue;
      }

      await this.prisma.drone.update({
        where: { id: droneId },
        data: {
          status: DroneStatus.OFFLINE,
          lastConnectionStatus: ConnectionStatus.LOST,
        },
      });
      this.gateway.emitDroneStatus(droneId, DroneStatus.OFFLINE);
    }
  }

  private async emitFleetSnapshot() {
    const snapshot = await this.fleetService.buildSnapshot();
    this.gateway.emitFleetSnapshot(snapshot);
  }
}

function toContractTelemetry(point: TelemetryPoint) {
  return {
    missionId: point.missionId,
    droneId: point.droneId,
    timestamp: point.timestamp.toISOString(),
    lat: point.lat,
    lon: point.lon,
    altitudeM: point.altitudeM,
    speedMps: point.speedMps,
    verticalSpeedMps: point.verticalSpeedMps,
    headingDeg: point.headingDeg,
    batteryPct: point.batteryPct,
    temperatureC: point.temperatureC,
    signalQualityPct: point.signalQualityPct,
    gpsSatellites: point.gpsSatellites,
    gpsFixType: point.gpsFixType,
    flightMode: point.flightMode,
    connectionStatus: point.connectionStatus,
    armed: point.armed,
  };
}
