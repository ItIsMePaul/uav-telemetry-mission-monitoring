import 'package:flutter_test/flutter_test.dart';
import 'package:uav_telemetry_frontend/features/telemetry/domain/telemetry_point.dart';

void main() {
  test('TelemetryPoint.fromJson keeps backend field names intact', () {
    final point = TelemetryPoint.fromJson({
      'missionId': 'mission-001',
      'droneId': 'uav-001',
      'timestamp': '2026-06-03T14:20:00.000Z',
      'lat': 49.8397,
      'lon': 24.0297,
      'altitudeM': 120.5,
      'speedMps': 14.2,
      'verticalSpeedMps': 1.1,
      'headingDeg': 95.0,
      'batteryPct': 88.0,
      'temperatureC': 34.5,
      'signalQualityPct': 91.0,
      'gpsSatellites': 14,
      'gpsFixType': 'THREE_D',
      'flightMode': 'MISSION',
      'connectionStatus': 'ONLINE',
      'armed': true,
    });

    expect(point.missionId, 'mission-001');
    expect(point.droneId, 'uav-001');
    expect(point.gpsFixType, GpsFixType.threeD);
    expect(point.flightMode, FlightMode.mission);
    expect(point.connectionStatus, ConnectionStatus.online);
    expect(point.altitudeM, 120.5);
  });
}
