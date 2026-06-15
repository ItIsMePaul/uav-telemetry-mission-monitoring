import '../../../core/utils/json_utils.dart';

enum GpsFixType { noFix, twoD, threeD }

enum FlightMode { idle, takeoff, mission, returnHome, landing, landed }

enum ConnectionStatus { online, degraded, lost }

extension GpsFixTypeX on GpsFixType {
  String get apiValue {
    return switch (this) {
      GpsFixType.noFix => 'NO_FIX',
      GpsFixType.twoD => 'TWO_D',
      GpsFixType.threeD => 'THREE_D',
    };
  }

  static GpsFixType fromString(String value) {
    return switch (value) {
      'NO_FIX' => GpsFixType.noFix,
      'TWO_D' => GpsFixType.twoD,
      'THREE_D' => GpsFixType.threeD,
      _ => GpsFixType.noFix,
    };
  }
}

extension FlightModeX on FlightMode {
  String get apiValue {
    return switch (this) {
      FlightMode.idle => 'IDLE',
      FlightMode.takeoff => 'TAKEOFF',
      FlightMode.mission => 'MISSION',
      FlightMode.returnHome => 'RETURN_HOME',
      FlightMode.landing => 'LANDING',
      FlightMode.landed => 'LANDED',
    };
  }

  static FlightMode fromString(String value) {
    return switch (value) {
      'IDLE' => FlightMode.idle,
      'TAKEOFF' => FlightMode.takeoff,
      'MISSION' => FlightMode.mission,
      'RETURN_HOME' => FlightMode.returnHome,
      'LANDING' => FlightMode.landing,
      'LANDED' => FlightMode.landed,
      _ => FlightMode.idle,
    };
  }
}

extension ConnectionStatusX on ConnectionStatus {
  String get apiValue {
    return switch (this) {
      ConnectionStatus.online => 'ONLINE',
      ConnectionStatus.degraded => 'DEGRADED',
      ConnectionStatus.lost => 'LOST',
    };
  }

  static ConnectionStatus fromString(String value) {
    return switch (value) {
      'ONLINE' => ConnectionStatus.online,
      'DEGRADED' => ConnectionStatus.degraded,
      'LOST' => ConnectionStatus.lost,
      _ => ConnectionStatus.degraded,
    };
  }
}

class TelemetryPoint {
  const TelemetryPoint({
    required this.missionId,
    required this.droneId,
    required this.timestamp,
    required this.lat,
    required this.lon,
    required this.altitudeM,
    required this.speedMps,
    required this.verticalSpeedMps,
    required this.headingDeg,
    required this.batteryPct,
    required this.temperatureC,
    required this.signalQualityPct,
    required this.gpsSatellites,
    required this.gpsFixType,
    required this.flightMode,
    required this.connectionStatus,
    required this.armed,
  });

  final String missionId;
  final String droneId;
  final DateTime timestamp;
  final double lat;
  final double lon;
  final double altitudeM;
  final double speedMps;
  final double verticalSpeedMps;
  final double headingDeg;
  final double batteryPct;
  final double temperatureC;
  final double signalQualityPct;
  final int gpsSatellites;
  final GpsFixType gpsFixType;
  final FlightMode flightMode;
  final ConnectionStatus connectionStatus;
  final bool armed;

  factory TelemetryPoint.fromJson(Map<String, dynamic> json) {
    return TelemetryPoint(
      missionId: readString(json, 'missionId'),
      droneId: readString(json, 'droneId'),
      timestamp: readDateTime(json, 'timestamp'),
      lat: readDouble(json, 'lat'),
      lon: readDouble(json, 'lon'),
      altitudeM: readDouble(json, 'altitudeM'),
      speedMps: readDouble(json, 'speedMps'),
      verticalSpeedMps: readDouble(json, 'verticalSpeedMps'),
      headingDeg: readDouble(json, 'headingDeg'),
      batteryPct: readDouble(json, 'batteryPct'),
      temperatureC: readDouble(json, 'temperatureC'),
      signalQualityPct: readDouble(json, 'signalQualityPct'),
      gpsSatellites: readInt(json, 'gpsSatellites'),
      gpsFixType: GpsFixTypeX.fromString(readString(json, 'gpsFixType')),
      flightMode: FlightModeX.fromString(readString(json, 'flightMode')),
      connectionStatus: ConnectionStatusX.fromString(
        readString(json, 'connectionStatus'),
      ),
      armed: json['armed'] == true,
    );
  }
}
