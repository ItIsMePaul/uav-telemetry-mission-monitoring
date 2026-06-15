import {
  Injectable,
  NotFoundException,
  OnModuleDestroy,
  OnModuleInit,
} from '@nestjs/common';
import { plainToInstance } from 'class-transformer';
import { validate } from 'class-validator';
import { TelemetryPoint } from '@prisma/client';
import { AlertEngineService } from '../alerts/alert-engine.service';
import { AlertsService } from '../alerts/alerts.service';
import { parseTelemetryTimestamp } from '../common/utils/time.util';
import { PrismaService } from '../database/prisma.service';
import { DroneTypesService } from '../drone-types/drone-types.service';
import { DronesService } from '../drones/drones.service';
import { FleetService } from '../fleet/fleet.service';
import { GeofencesService } from '../geofences/geofences.service';
import { MissionsService } from '../missions/missions.service';
import {
  BatchTelemetryResult,
  TelemetryIngestResult,
} from './dto/telemetry-response.dto';
import { CreateTelemetryDto } from './dto/create-telemetry.dto';
import { TelemetryGateway } from './telemetry.gateway';

const configuredIdleFleetSnapshotMs = Number(
  process.env.FLEET_IDLE_SNAPSHOT_MS ?? 5000,
);
const IDLE_FLEET_SNAPSHOT_MS =
  Number.isFinite(configuredIdleFleetSnapshotMs) &&
  configuredIdleFleetSnapshotMs > 0
    ? configuredIdleFleetSnapshotMs
    : 5000;
const configuredFleetSnapshotDebounceMs = Number(
  process.env.FLEET_SNAPSHOT_DEBOUNCE_MS ?? 350,
);
const FLEET_SNAPSHOT_DEBOUNCE_MS =
  Number.isFinite(configuredFleetSnapshotDebounceMs) &&
  configuredFleetSnapshotDebounceMs > 0
    ? configuredFleetSnapshotDebounceMs
    : 350;

@Injectable()
export class TelemetryService implements OnModuleInit, OnModuleDestroy {
  private lastFleetSnapshotEmitAt = 0;
  private fleetSnapshotTimer?: NodeJS.Timeout;
  private idleFleetSnapshotTimer?: NodeJS.Timeout;

  constructor(
    private readonly prisma: PrismaService,
    private readonly dronesService: DronesService,
    private readonly missionsService: MissionsService,
    private readonly droneTypesService: DroneTypesService,
    private readonly alertEngine: AlertEngineService,
    private readonly alertsService: AlertsService,
    private readonly fleetService: FleetService,
    private readonly geofencesService: GeofencesService,
    private readonly gateway: TelemetryGateway,
  ) {}

  onModuleInit() {
    this.idleFleetSnapshotTimer = setInterval(() => {
      void this.emitFleetSnapshot().catch(() => undefined);
    }, IDLE_FLEET_SNAPSHOT_MS);
  }

  onModuleDestroy() {
    if (this.fleetSnapshotTimer) {
      clearTimeout(this.fleetSnapshotTimer);
      this.fleetSnapshotTimer = undefined;
    }
    if (this.idleFleetSnapshotTimer) {
      clearInterval(this.idleFleetSnapshotTimer);
      this.idleFleetSnapshotTimer = undefined;
    }
  }

  async ingest(dto: CreateTelemetryDto): Promise<TelemetryIngestResult> {
    // Main ingest path: store the packet, update live drone state, then raise or
    // clear alerts from the same payload.
    const timestamp = parseTelemetryTimestamp(dto.timestamp);
    const receivedAt = new Date();
    const drone = await this.dronesService.ensureForTelemetry(dto.droneId);
    await this.missionsService.ensureForTelemetry(dto.missionId, dto.droneId, timestamp);

    const profile = await this.droneTypesService.getRequired(drone.typeCode);

    const telemetry = await this.prisma.telemetryPoint.create({
      data: {
        missionId: dto.missionId,
        droneId: dto.droneId,
        timestamp,
        lat: dto.lat,
        lon: dto.lon,
        altitudeM: dto.altitudeM,
        speedMps: dto.speedMps,
        verticalSpeedMps: dto.verticalSpeedMps,
        headingDeg: dto.headingDeg,
        batteryPct: dto.batteryPct,
        temperatureC: dto.temperatureC,
        signalQualityPct: dto.signalQualityPct,
        gpsSatellites: dto.gpsSatellites,
        gpsFixType: dto.gpsFixType,
        flightMode: dto.flightMode,
        connectionStatus: dto.connectionStatus,
        armed: dto.armed,
      },
    });

    const updatedDrone = await this.dronesService.updateLatestState({
      droneId: dto.droneId,
      seenAt: receivedAt,
      lat: dto.lat,
      lon: dto.lon,
      batteryPct: dto.batteryPct,
      signalQualityPct: dto.signalQualityPct,
    });

    const activeGeofences = await this.geofencesService.listActive();
    const alertCandidates = this.alertEngine.evaluate(dto, profile, activeGeofences);
    const alertsResolved = await this.alertsService.resolveInactiveAlerts(
      dto.missionId,
      dto.droneId,
      alertCandidates,
    );
    const alertsCreated = await this.alertsService.createMissingAlerts(
      dto.missionId,
      dto.droneId,
      timestamp,
      alertCandidates,
    );

    await this.missionsService.incrementAlertCount(dto.missionId, alertsCreated.length);

    const liveTelemetry = {
      ...dto,
      connectionStatus: updatedDrone.lastConnectionStatus ?? dto.connectionStatus,
    };

    this.gateway.emitTelemetryUpdate(dto.missionId, dto.droneId, liveTelemetry);
    if (updatedDrone.status !== drone.status) {
      this.gateway.emitDroneStatus(dto.droneId, updatedDrone.status);
    }
    for (const alert of alertsResolved) {
      this.gateway.emitAlertResolved(alert.missionId, alert.droneId, alert);
    }
    for (const alert of alertsCreated) {
      this.gateway.emitAlertCreated(dto.missionId, dto.droneId, alert);
    }
    await this.maybeEmitFleetSnapshot();

    return {
      accepted: true,
      telemetryId: telemetry.id,
      missionId: dto.missionId,
      droneId: dto.droneId,
      alertsCreated: alertsCreated.map((alert) => alert.id),
    };
  }

  async ingestBatch(rawPackets: unknown[]): Promise<BatchTelemetryResult> {
    const results: TelemetryIngestResult[] = [];

    for (const rawPacket of rawPackets) {
      const validation = await this.validateRawPacket(rawPacket);

      if (!validation.ok) {
        results.push({
          accepted: false,
          missionId: validation.missionId,
          droneId: validation.droneId,
          alertsCreated: [],
          error: validation.error,
        });
        continue;
      }

      try {
        results.push(await this.ingest(validation.dto));
      } catch (error) {
        results.push({
          accepted: false,
          missionId: validation.dto.missionId,
          droneId: validation.dto.droneId,
          alertsCreated: [],
          error: error instanceof Error ? error.message : 'unknown ingest error',
        });
      }
    }

    const saved = results.filter((result) => result.accepted).length;

    return {
      accepted: saved > 0,
      received: rawPackets.length,
      saved,
      failed: rawPackets.length - saved,
      results,
    };
  }

  async getLatest(droneId: string) {
    const telemetry = await this.prisma.telemetryPoint.findFirst({
      where: { droneId },
      orderBy: { timestamp: 'desc' },
    });

    if (!telemetry) {
      throw new NotFoundException(`latest telemetry not found for drone: ${droneId}`);
    }

    return {
      droneId,
      telemetry: this.toContractTelemetry(telemetry),
    };
  }

  private maybeEmitFleetSnapshot() {
    const now = Date.now();

    // Let a multi-drone tick finish before building the fleet snapshot; this
    // avoids one-frame online/offline flicker in the UI.
    if (now - this.lastFleetSnapshotEmitAt < 1000 || this.fleetSnapshotTimer) {
      return;
    }

    this.fleetSnapshotTimer = setTimeout(() => {
      this.fleetSnapshotTimer = undefined;
      void this.emitFleetSnapshot();
    }, FLEET_SNAPSHOT_DEBOUNCE_MS);
  }

  private async emitFleetSnapshot() {
    this.lastFleetSnapshotEmitAt = Date.now();
    const snapshot = await this.fleetService.buildSnapshot();
    this.gateway.emitFleetSnapshot(snapshot);
  }

  private async validateRawPacket(rawPacket: unknown): Promise<
    | { ok: true; dto: CreateTelemetryDto }
    | { ok: false; missionId: string; droneId: string; error: string }
  > {
    const dto = plainToInstance(CreateTelemetryDto, rawPacket);
    const errors = await validate(dto, {
      whitelist: true,
      forbidNonWhitelisted: true,
    });

    if (errors.length > 0) {
      const packet = rawPacket as Partial<CreateTelemetryDto>;
      return {
        ok: false,
        missionId: typeof packet?.missionId === 'string' ? packet.missionId : 'unknown',
        droneId: typeof packet?.droneId === 'string' ? packet.droneId : 'unknown',
        error: errors
          .map((error) => Object.values(error.constraints ?? {}).join(', '))
          .filter(Boolean)
          .join('; '),
      };
    }

    return { ok: true, dto };
  }

  private toContractTelemetry(point: TelemetryPoint) {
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
}
