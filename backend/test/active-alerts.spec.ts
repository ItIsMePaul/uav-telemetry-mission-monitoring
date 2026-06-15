import assert from 'node:assert/strict';
import {
  AlertSeverity,
  AlertType,
  ConnectionStatus,
  DroneTypeProfile,
  FlightMode,
  GpsFixType,
} from '@prisma/client';
import {
  activeAlertSeverity,
  buildActiveAlertState,
} from '../src/alerts/active-alerts.util';
import { AlertEngineService } from '../src/alerts/alert-engine.service';
import { CreateTelemetryDto } from '../src/telemetry/dto/create-telemetry.dto';

const profile = {
  platformClass: 'MULTIROTOR_QUAD',
  alertThresholds: {
    lowBatteryPct: 25,
    criticalBatteryPct: 15,
    lowSignalPct: 45,
    lostSignalPct: 20,
    gpsWeakMinSatellites: 7,
    highTemperatureC: 80,
  },
  limits: {
    minAltitudeM: 20,
    maxAltitudeM: 300,
    minSpeedMps: 0,
    cruiseSpeedMps: 12,
    maxSpeedMps: 22,
  },
} as unknown as DroneTypeProfile;

function telemetry(
  override: Partial<CreateTelemetryDto> = {},
): CreateTelemetryDto {
  return {
    missionId: 'mission-001',
    droneId: 'uav-001',
    timestamp: '2026-06-12T10:00:00.000Z',
    lat: 49.8397,
    lon: 24.0297,
    altitudeM: 120,
    speedMps: 12,
    verticalSpeedMps: 0,
    headingDeg: 90,
    batteryPct: 80,
    temperatureC: 30,
    signalQualityPct: 90,
    gpsSatellites: 14,
    gpsFixType: GpsFixType.THREE_D,
    flightMode: FlightMode.MISSION,
    connectionStatus: ConnectionStatus.ONLINE,
    armed: true,
    ...override,
  };
}

function types(candidates: { type: AlertType }[]): AlertType[] {
  return candidates.map((candidate) => candidate.type);
}

function testAlertEngineBatteryPriority() {
  const engine = new AlertEngineService();

  assert.deepEqual(types(engine.evaluate(telemetry({ batteryPct: 18 }), profile)), [
    AlertType.LOW_BATTERY,
  ]);

  assert.deepEqual(types(engine.evaluate(telemetry({ batteryPct: 12 }), profile)), [
    AlertType.CRITICAL_BATTERY,
  ]);
}

function testAlertEngineSignalPriority() {
  const engine = new AlertEngineService();

  assert.deepEqual(
    types(engine.evaluate(telemetry({ signalQualityPct: 30 }), profile)),
    [AlertType.LOW_SIGNAL],
  );

  const criticalSignal = engine.evaluate(
    telemetry({
      connectionStatus: ConnectionStatus.LOST,
      signalQualityPct: 10,
    }),
    profile,
  );
  assert.deepEqual(types(criticalSignal), [AlertType.LOW_SIGNAL]);
  assert.equal(criticalSignal[0]?.severity, AlertSeverity.CRITICAL);
}

function testActiveAlertState() {
  const alerts = [
    {
      id: 'alert-low',
      droneId: 'uav-001',
      type: AlertType.LOW_BATTERY,
      severity: AlertSeverity.WARNING,
      resolved: false,
    },
    {
      id: 'alert-critical',
      droneId: 'uav-001',
      type: AlertType.CRITICAL_BATTERY,
      severity: AlertSeverity.CRITICAL,
      resolved: false,
    },
    {
      id: 'alert-resolved',
      droneId: 'uav-001',
      type: AlertType.LOW_SIGNAL,
      severity: AlertSeverity.WARNING,
      resolved: true,
    },
    {
      id: 'alert-offline',
      droneId: 'uav-002',
      type: AlertType.HIGH_TEMPERATURE,
      severity: AlertSeverity.WARNING,
      resolved: false,
    },
  ];

  const state = buildActiveAlertState(alerts, ['uav-001']);

  assert.equal(state.alerts.length, 2);
  assert.equal(state.warningAlerts, 1);
  assert.equal(state.criticalAlerts, 1);
  assert.deepEqual(state.activeAlertTypesByDroneId.get('uav-001'), [
    AlertType.LOW_BATTERY,
    AlertType.CRITICAL_BATTERY,
  ]);
  assert.equal(
    activeAlertSeverity(state.alertsByDroneId.get('uav-001') ?? []),
    AlertSeverity.CRITICAL,
  );
  assert.equal(state.alertsByDroneId.has('uav-002'), false);
}

testAlertEngineBatteryPriority();
testAlertEngineSignalPriority();
testActiveAlertState();

console.log('active alert tests passed');
