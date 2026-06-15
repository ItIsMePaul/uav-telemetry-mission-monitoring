import 'package:flutter_test/flutter_test.dart';
import 'package:uav_telemetry_frontend/features/alerts/domain/alert_models.dart';
import 'package:uav_telemetry_frontend/features/alerts/domain/display_alert.dart';
import 'package:uav_telemetry_frontend/features/fleet/domain/fleet_models.dart';
import 'package:uav_telemetry_frontend/features/telemetry/domain/telemetry_point.dart';

void main() {
  test('FleetSnapshot parses backend active alerts and active alert types', () {
    final snapshot = FleetSnapshot.fromJson({
      'timestamp': '2026-06-12T10:00:00.000Z',
      'summary': {
        'totalDrones': 1,
        'activeDrones': 1,
        'offlineDrones': 0,
        'activeMissions': 1,
        'warningAlerts': 1,
        'criticalAlerts': 0,
        'averageBatteryPct': 22,
        'averageSignalQualityPct': 92,
      },
      'drones': [
        {
          'droneId': 'uav-001',
          'callsign': 'UAV Alpha',
          'typeCode': 'LIGHT_QUAD_RECON',
          'missionId': 'mission-001',
          'lat': 49.8397,
          'lon': 24.0297,
          'altitudeM': 120,
          'speedMps': 12,
          'headingDeg': 90,
          'batteryPct': 22,
          'signalQualityPct': 92,
          'connectionStatus': 'ONLINE',
          'alertSeverity': 'WARNING',
          'activeAlertTypes': ['LOW_BATTERY'],
          'lastSeenAt': '2026-06-12T10:00:00.000Z',
        }
      ],
      'activeAlerts': [
        {
          'id': 'alert-001',
          'missionId': 'mission-001',
          'droneId': 'uav-001',
          'type': 'LOW_BATTERY',
          'severity': 'WARNING',
          'message': 'Battery level at or below low threshold',
          'timestamp': '2026-06-12T10:00:00.000Z',
          'resolved': false,
        }
      ],
    });

    expect(snapshot.activeAlerts, hasLength(1));
    expect(snapshot.activeAlerts.single.type, AlertType.lowBattery);
    expect(snapshot.drones.single.activeAlertTypes, [AlertType.lowBattery]);
    expect(snapshot.drones.single.alertSeverity, AlertSeverity.warning);
  });

  test('buildDisplayAlerts does not fabricate low battery alerts', () {
    final drone = FleetDroneState(
      droneId: 'uav-001',
      callsign: 'UAV Alpha',
      typeCode: 'LIGHT_QUAD_RECON',
      missionId: 'mission-001',
      lat: 49.8397,
      lon: 24.0297,
      altitudeM: 120,
      speedMps: 12,
      headingDeg: 90,
      batteryPct: 10,
      signalQualityPct: 92,
      connectionStatus: ConnectionStatus.online,
      alertSeverity: null,
      activeAlertTypes: const [],
      lastSeenAt: DateTime.utc(2026, 6, 12, 10),
    );

    expect(buildDisplayAlerts(const [], [drone]), isEmpty);
  });
}
