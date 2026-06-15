import { Injectable } from '@nestjs/common';
import { ConnectionStatus, Drone, DroneStatus } from '@prisma/client';
import { PrismaService } from '../database/prisma.service';
import { DroneTypesService } from '../drone-types/drone-types.service';
import { CreateDroneDto } from './dto/create-drone.dto';

const ONLINE_SIGNAL_PCT = 60;

type TelemetryIdentity = {
  droneId: string;
  seenAt: Date;
  lat: number;
  lon: number;
  batteryPct: number;
  signalQualityPct: number;
};

@Injectable()
export class DronesService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly droneTypesService: DroneTypesService,
  ) {}

  async create(dto: CreateDroneDto) {
    await this.droneTypesService.getRequired(dto.typeCode);

    return this.prisma.drone.upsert({
      where: { id: dto.id },
      update: {
        callsign: dto.callsign,
        model: dto.model,
        typeCode: dto.typeCode,
      },
      create: {
        id: dto.id,
        callsign: dto.callsign,
        model: dto.model,
        typeCode: dto.typeCode,
      },
    });
  }

  async list() {
    const items = await this.prisma.drone.findMany({
      orderBy: { id: 'asc' },
    });

    return { items };
  }

  async ensureForTelemetry(droneId: string): Promise<Drone> {
    const existing = await this.prisma.drone.findUnique({
      where: { id: droneId },
    });

    if (existing) {
      return existing;
    }

    const defaultProfile = await this.droneTypesService.getDefaultProfile();

    // Telemetry packets do not carry type metadata, so unregistered simulator
    // drones get the default profile until POST /drones supplies the real one.
    return this.prisma.drone.create({
      data: {
        id: droneId,
        callsign: droneId,
        model: 'Auto-created simulator drone',
        typeCode: defaultProfile.code,
        status: DroneStatus.IDLE,
      },
    });
  }

  async updateLatestState(input: TelemetryIdentity) {
    const connectionStatus = connectionStatusForFreshTelemetry(input);
    const current = await this.prisma.drone.findUnique({
      where: { id: input.droneId },
    });

    if (current?.lastSeenAt && input.seenAt < current.lastSeenAt) {
      return current;
    }

    // Store receive time, not packet timestamp, so slow simulator streams do not
    // look stale while packets are still arriving.
    return this.prisma.drone.update({
      where: { id: input.droneId },
      data: {
        status: DroneStatus.ACTIVE,
        lastSeenAt: input.seenAt,
        lastLat: input.lat,
        lastLon: input.lon,
        lastBatteryPct: input.batteryPct,
        lastSignalQualityPct: input.signalQualityPct,
        lastConnectionStatus: connectionStatus,
      },
    });
  }

  async getHistory(
    droneId: string,
    pagination: { limit: number; offset: number },
  ) {
    const points = await this.prisma.telemetryPoint.findMany({
      where: { droneId },
      orderBy: { timestamp: 'desc' },
      take: pagination.limit,
      skip: pagination.offset,
    });

    return {
      droneId,
      count: points.length,
      points,
    };
  }
}

function connectionStatusForFreshTelemetry(input: TelemetryIdentity) {
  if (input.signalQualityPct >= ONLINE_SIGNAL_PCT) {
    return ConnectionStatus.ONLINE;
  }

  // Fresh packets are reachable by definition; LOST is only for stale drones.
  return ConnectionStatus.DEGRADED;
}
