import '../../../core/utils/json_utils.dart';

enum AlertType {
  lowBattery,
  criticalBattery,
  geofenceBreach,
  lostTelemetry,
  highTemperature,
  lowSignal,
  gpsWeak,
  droneLimitExceeded,
}

enum AlertSeverity { info, warning, critical }

extension AlertTypeX on AlertType {
  String get apiValue {
    return switch (this) {
      AlertType.lowBattery => 'LOW_BATTERY',
      AlertType.criticalBattery => 'CRITICAL_BATTERY',
      AlertType.geofenceBreach => 'GEOFENCE_BREACH',
      AlertType.lostTelemetry => 'LOST_TELEMETRY',
      AlertType.highTemperature => 'HIGH_TEMPERATURE',
      AlertType.lowSignal => 'LOW_SIGNAL',
      AlertType.gpsWeak => 'GPS_WEAK',
      AlertType.droneLimitExceeded => 'DRONE_LIMIT_EXCEEDED',
    };
  }

  static AlertType? fromNullableString(String? value) {
    return switch (value) {
      'LOW_BATTERY' => AlertType.lowBattery,
      'CRITICAL_BATTERY' => AlertType.criticalBattery,
      'GEOFENCE_BREACH' => AlertType.geofenceBreach,
      'LOST_TELEMETRY' => AlertType.lostTelemetry,
      'HIGH_TEMPERATURE' => AlertType.highTemperature,
      'LOW_SIGNAL' => AlertType.lowSignal,
      'GPS_WEAK' => AlertType.gpsWeak,
      'DRONE_LIMIT_EXCEEDED' => AlertType.droneLimitExceeded,
      _ => null,
    };
  }

  static AlertType fromString(String value) {
    return fromNullableString(value) ?? AlertType.lowSignal;
  }
}

extension AlertSeverityX on AlertSeverity {
  String get apiValue {
    return switch (this) {
      AlertSeverity.info => 'INFO',
      AlertSeverity.warning => 'WARNING',
      AlertSeverity.critical => 'CRITICAL',
    };
  }

  static AlertSeverity? fromNullableString(String? value) {
    return switch (value) {
      'INFO' => AlertSeverity.info,
      'WARNING' => AlertSeverity.warning,
      'CRITICAL' => AlertSeverity.critical,
      _ => null,
    };
  }

  static AlertSeverity fromString(String value) {
    return fromNullableString(value) ?? AlertSeverity.info;
  }
}

class AlertModel {
  const AlertModel({
    required this.id,
    required this.missionId,
    required this.droneId,
    required this.type,
    required this.severity,
    required this.message,
    required this.timestamp,
    required this.resolved,
  });

  final String id;
  final String missionId;
  final String droneId;
  final AlertType type;
  final AlertSeverity severity;
  final String message;
  final DateTime timestamp;
  final bool resolved;

  factory AlertModel.fromJson(Map<String, dynamic> json) {
    return AlertModel(
      id: readString(json, 'id'),
      missionId: readString(json, 'missionId'),
      droneId: readString(json, 'droneId'),
      type: AlertTypeX.fromString(readString(json, 'type')),
      severity: AlertSeverityX.fromString(readString(json, 'severity')),
      message: readString(json, 'message', 'Alert'),
      timestamp: readDateTime(json, 'timestamp'),
      resolved: json['resolved'] == true,
    );
  }
}
