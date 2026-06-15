import '../../../core/utils/json_utils.dart';
import '../../telemetry/domain/telemetry_point.dart';

enum DroneStatus { idle, active, offline, maintenance }

extension DroneStatusX on DroneStatus {
  String get apiValue {
    return switch (this) {
      DroneStatus.idle => 'IDLE',
      DroneStatus.active => 'ACTIVE',
      DroneStatus.offline => 'OFFLINE',
      DroneStatus.maintenance => 'MAINTENANCE',
    };
  }

  static DroneStatus fromString(String value) {
    return switch (value) {
      'IDLE' => DroneStatus.idle,
      'ACTIVE' => DroneStatus.active,
      'OFFLINE' => DroneStatus.offline,
      'MAINTENANCE' => DroneStatus.maintenance,
      _ => DroneStatus.idle,
    };
  }
}

class Drone {
  const Drone({
    required this.id,
    required this.callsign,
    required this.model,
    required this.typeCode,
    required this.status,
    required this.lastSeenAt,
    required this.lastLat,
    required this.lastLon,
    required this.lastBatteryPct,
    required this.lastSignalQualityPct,
    required this.lastConnectionStatus,
  });

  final String id;
  final String callsign;
  final String? model;
  final String typeCode;
  final DroneStatus status;
  final DateTime? lastSeenAt;
  final double? lastLat;
  final double? lastLon;
  final double? lastBatteryPct;
  final double? lastSignalQualityPct;
  final ConnectionStatus? lastConnectionStatus;

  factory Drone.fromJson(Map<String, dynamic> json) {
    final connection = readString(json, 'lastConnectionStatus');
    return Drone(
      id: readString(json, 'id'),
      callsign: readString(json, 'callsign'),
      model: json['model'] as String?,
      typeCode: readString(json, 'typeCode'),
      status: DroneStatusX.fromString(readString(json, 'status')),
      lastSeenAt: readDateTimeOrNull(json, 'lastSeenAt'),
      lastLat: json['lastLat'] is num ? readDouble(json, 'lastLat') : null,
      lastLon: json['lastLon'] is num ? readDouble(json, 'lastLon') : null,
      lastBatteryPct: json['lastBatteryPct'] is num
          ? readDouble(json, 'lastBatteryPct')
          : null,
      lastSignalQualityPct: json['lastSignalQualityPct'] is num
          ? readDouble(json, 'lastSignalQualityPct')
          : null,
      lastConnectionStatus:
          connection.isEmpty ? null : ConnectionStatusX.fromString(connection),
    );
  }
}
