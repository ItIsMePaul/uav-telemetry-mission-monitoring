import { Injectable } from '@nestjs/common';
import { AlertSeverity, AlertType, DroneTypeProfile, FlightMode, Geofence, GpsFixType } from '@prisma/client';
import { distanceMeters, GeoPoint, pointInPolygon } from '../common/utils/geo.util';
import { CreateTelemetryDto } from '../telemetry/dto/create-telemetry.dto';

export type AlertCandidate = {
  type: AlertType;
  severity: AlertSeverity;
  message: string;
};

type AlertThresholds = {
  lowBatteryPct: number;
  criticalBatteryPct: number;
  lowSignalPct: number;
  lostSignalPct: number;
  gpsWeakMinSatellites: number;
  highTemperatureC: number;
  minAltitudeM: number;
  maxAltitudeM: number;
  minSpeedMps: number;
  maxSpeedMps: number;
};

@Injectable()
export class AlertEngineService {
  evaluate(dto: CreateTelemetryDto, profile: DroneTypeProfile, geofences: Geofence[] = []): AlertCandidate[] {
    const thresholds = this.thresholds(profile);
    const alerts: AlertCandidate[] = [];

    if (dto.batteryPct <= thresholds.criticalBatteryPct) {
      alerts.push({
        type: AlertType.CRITICAL_BATTERY,
        severity: AlertSeverity.CRITICAL,
        message: 'Battery level at or below critical threshold',
      });
    } else if (dto.batteryPct <= thresholds.lowBatteryPct) {
      alerts.push({
        type: AlertType.LOW_BATTERY,
        severity: AlertSeverity.WARNING,
        message: 'Battery level at or below low threshold',
      });
    }

    if (dto.signalQualityPct < thresholds.lostSignalPct) {
      alerts.push({
        type: AlertType.LOW_SIGNAL,
        severity: AlertSeverity.CRITICAL,
        message: 'Signal quality below critical threshold',
      });
    } else if (dto.signalQualityPct < thresholds.lowSignalPct) {
      alerts.push({
        type: AlertType.LOW_SIGNAL,
        severity: AlertSeverity.WARNING,
        message: 'Signal quality below low threshold',
      });
    }

    if (dto.gpsFixType !== GpsFixType.THREE_D || dto.gpsSatellites < thresholds.gpsWeakMinSatellites) {
      alerts.push({
        type: AlertType.GPS_WEAK,
        severity: AlertSeverity.WARNING,
        message: 'GPS fix is weak or satellite count is below threshold',
      });
    }

    if (dto.temperatureC > thresholds.highTemperatureC) {
      alerts.push({
        type: AlertType.HIGH_TEMPERATURE,
        severity: AlertSeverity.WARNING,
        message: 'Drone temperature above high threshold',
      });
    }

    if (isGeofenceBreach({ lat: dto.lat, lon: dto.lon }, geofences)) {
      alerts.push({
        type: AlertType.GEOFENCE_BREACH,
        severity: AlertSeverity.CRITICAL,
        message: 'Drone position is outside the active geofence',
      });
    }

    // Takeoff, landing, landed, and idle packets can sit below mission minimums.
    const transitionalModes: FlightMode[] = [
      FlightMode.IDLE,
      FlightMode.TAKEOFF,
      FlightMode.LANDING,
      FlightMode.LANDED,
    ];
    const transitionalState = transitionalModes.includes(dto.flightMode);
    const minAltitudeM = transitionalState ? 0 : thresholds.minAltitudeM;
    const minSpeedMps = transitionalState ? 0 : thresholds.minSpeedMps;

    if (
      dto.altitudeM < minAltitudeM ||
      dto.altitudeM > thresholds.maxAltitudeM ||
      dto.speedMps < minSpeedMps ||
      dto.speedMps > thresholds.maxSpeedMps
    ) {
      alerts.push({
        type: AlertType.DRONE_LIMIT_EXCEEDED,
        severity: AlertSeverity.WARNING,
        message: 'Telemetry exceeded drone type profile limits',
      });
    }

    return alerts;
  }

  private thresholds(profile: DroneTypeProfile): AlertThresholds {
    // Profile JSON keeps these thresholds type-aware without changing telemetry.
    const raw = profile.alertThresholds as unknown as Partial<AlertThresholds>;
    const limits = profile.limits as unknown as ProfileLimits;
    const rawMinSpeedMps = numberOr(raw.minSpeedMps ?? limits.minSpeedMps, 0);
    const maxSpeedMps = numberOr(raw.maxSpeedMps ?? limits.maxSpeedMps, Number.MAX_SAFE_INTEGER);
    const cruiseSpeedMps = numberOr(limits.cruiseSpeedMps, rawMinSpeedMps);

    return {
      lowBatteryPct: numberOr(raw.lowBatteryPct, 25),
      criticalBatteryPct: numberOr(raw.criticalBatteryPct, 15),
      lowSignalPct: numberOr(raw.lowSignalPct, 45),
      lostSignalPct: numberOr(raw.lostSignalPct, 20),
      gpsWeakMinSatellites: numberOr(raw.gpsWeakMinSatellites, 7),
      highTemperatureC: numberOr(raw.highTemperatureC, 80),
      minAltitudeM: numberOr(raw.minAltitudeM ?? limits.minAltitudeM, 0),
      maxAltitudeM: numberOr(raw.maxAltitudeM ?? limits.maxAltitudeM, Number.MAX_SAFE_INTEGER),
      minSpeedMps: effectiveMissionMinSpeedMps(profile, rawMinSpeedMps, cruiseSpeedMps, maxSpeedMps),
      maxSpeedMps,
    };
  }
}

type CircleGeofence = {
  type: 'CIRCLE';
  centerLat: number;
  centerLon: number;
  radiusM: number;
};

type PolygonGeofence = {
  type: 'POLYGON';
  points?: GeoPoint[];
  polygon?: GeoPoint[];
};

type ProfileLimits = Partial<AlertThresholds> & {
  cruiseSpeedMps?: number;
};

function isGeofenceBreach(point: GeoPoint, geofences: Geofence[]): boolean {
  const supported = geofences
    .map((geofence) => parseGeofenceDefinition(geofence.polygonJson))
    .filter((definition): definition is CircleGeofence | PolygonGeofence => definition !== null);

  if (supported.length === 0) {
    return false;
  }

  return !supported.some((definition) => isInsideGeofence(point, definition));
}

function parseGeofenceDefinition(value: unknown): CircleGeofence | PolygonGeofence | null {
  if (!isRecord(value)) {
    return null;
  }

  if (value.type === 'CIRCLE') {
    const centerLat = value.centerLat;
    const centerLon = value.centerLon;
    const radiusM = value.radiusM;

    if (
      typeof centerLat === 'number' &&
      typeof centerLon === 'number' &&
      typeof radiusM === 'number' &&
      Number.isFinite(radiusM) &&
      radiusM > 0
    ) {
      return {
        type: 'CIRCLE',
        centerLat,
        centerLon,
        radiusM,
      };
    }
  }

  if (value.type === 'POLYGON') {
    const points = parsePoints(value.points) ?? parsePoints(value.polygon);
    if (points !== null) {
      return { type: 'POLYGON', points };
    }
  }

  return null;
}

function isInsideGeofence(point: GeoPoint, definition: CircleGeofence | PolygonGeofence): boolean {
  if (definition.type === 'CIRCLE') {
    return (
      distanceMeters(point, {
        lat: definition.centerLat,
        lon: definition.centerLon,
      }) <= definition.radiusM
    );
  }

  return pointInPolygon(point, definition.points ?? definition.polygon ?? []);
}

function parsePoints(value: unknown): GeoPoint[] | null {
  if (!Array.isArray(value)) {
    return null;
  }

  const points = value.filter(
    (point): point is GeoPoint =>
      isRecord(point) &&
      typeof point.lat === 'number' &&
      typeof point.lon === 'number' &&
      Number.isFinite(point.lat) &&
      Number.isFinite(point.lon),
  );

  return points.length >= 3 ? points : null;
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function effectiveMissionMinSpeedMps(
  profile: DroneTypeProfile,
  rawMinSpeedMps: number,
  cruiseSpeedMps: number,
  maxSpeedMps: number,
): number {
  if (profile.platformClass === 'VTOL_FIXED_WING' && cruiseSpeedMps > 0) {
    return Math.max(rawMinSpeedMps, Math.min(cruiseSpeedMps * 0.5, maxSpeedMps));
  }

  return rawMinSpeedMps;
}

function numberOr(value: unknown, fallback: number): number {
  return typeof value === 'number' && Number.isFinite(value) ? value : fallback;
}
