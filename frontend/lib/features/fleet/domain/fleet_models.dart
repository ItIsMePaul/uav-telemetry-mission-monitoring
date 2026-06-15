import '../../../core/utils/json_utils.dart';
import '../../alerts/domain/alert_models.dart';
import '../../telemetry/domain/telemetry_point.dart';

class FleetSummary {
  const FleetSummary({
    required this.timestamp,
    required this.totalDrones,
    required this.activeDrones,
    required this.offlineDrones,
    required this.activeMissions,
    required this.warningAlerts,
    required this.criticalAlerts,
    required this.averageBatteryPct,
    required this.averageSignalQualityPct,
  });

  final DateTime timestamp;
  final int totalDrones;
  final int activeDrones;
  final int offlineDrones;
  final int activeMissions;
  final int warningAlerts;
  final int criticalAlerts;
  final double? averageBatteryPct;
  final double? averageSignalQualityPct;

  FleetSummary copyWith({
    DateTime? timestamp,
    int? totalDrones,
    int? activeDrones,
    int? offlineDrones,
    int? activeMissions,
    int? warningAlerts,
    int? criticalAlerts,
    double? averageBatteryPct,
    double? averageSignalQualityPct,
  }) {
    return FleetSummary(
      timestamp: timestamp ?? this.timestamp,
      totalDrones: totalDrones ?? this.totalDrones,
      activeDrones: activeDrones ?? this.activeDrones,
      offlineDrones: offlineDrones ?? this.offlineDrones,
      activeMissions: activeMissions ?? this.activeMissions,
      warningAlerts: warningAlerts ?? this.warningAlerts,
      criticalAlerts: criticalAlerts ?? this.criticalAlerts,
      averageBatteryPct: averageBatteryPct ?? this.averageBatteryPct,
      averageSignalQualityPct:
          averageSignalQualityPct ?? this.averageSignalQualityPct,
    );
  }

  factory FleetSummary.fromJson(Map<String, dynamic> json) {
    return FleetSummary(
      timestamp: readDateTime(json, 'timestamp'),
      totalDrones: readInt(json, 'totalDrones'),
      activeDrones: readInt(json, 'activeDrones'),
      offlineDrones: readInt(json, 'offlineDrones'),
      activeMissions: readInt(json, 'activeMissions'),
      warningAlerts: readInt(json, 'warningAlerts'),
      criticalAlerts: readInt(json, 'criticalAlerts'),
      averageBatteryPct: json['averageBatteryPct'] is num
          ? readDouble(json, 'averageBatteryPct')
          : null,
      averageSignalQualityPct: json['averageSignalQualityPct'] is num
          ? readDouble(json, 'averageSignalQualityPct')
          : null,
    );
  }
}

class FleetDroneState {
  const FleetDroneState({
    required this.droneId,
    required this.callsign,
    required this.typeCode,
    required this.missionId,
    required this.lat,
    required this.lon,
    required this.altitudeM,
    required this.speedMps,
    required this.headingDeg,
    required this.batteryPct,
    required this.signalQualityPct,
    required this.connectionStatus,
    required this.alertSeverity,
    required this.activeAlertTypes,
    required this.lastSeenAt,
  });

  final String droneId;
  final String callsign;
  final String typeCode;
  final String? missionId;
  final double? lat;
  final double? lon;
  final double? altitudeM;
  final double? speedMps;
  final double? headingDeg;
  final double? batteryPct;
  final double? signalQualityPct;
  final ConnectionStatus? connectionStatus;
  final AlertSeverity? alertSeverity;
  final List<AlertType> activeAlertTypes;
  final DateTime? lastSeenAt;

  factory FleetDroneState.fromJson(Map<String, dynamic> json) {
    final connection = readString(json, 'connectionStatus');
    return FleetDroneState(
      droneId: readString(json, 'droneId'),
      callsign: readString(json, 'callsign'),
      typeCode: readString(json, 'typeCode'),
      missionId: json['missionId'] as String?,
      lat: json['lat'] is num ? readDouble(json, 'lat') : null,
      lon: json['lon'] is num ? readDouble(json, 'lon') : null,
      altitudeM:
          json['altitudeM'] is num ? readDouble(json, 'altitudeM') : null,
      speedMps: json['speedMps'] is num ? readDouble(json, 'speedMps') : null,
      headingDeg:
          json['headingDeg'] is num ? readDouble(json, 'headingDeg') : null,
      batteryPct:
          json['batteryPct'] is num ? readDouble(json, 'batteryPct') : null,
      signalQualityPct: json['signalQualityPct'] is num
          ? readDouble(json, 'signalQualityPct')
          : null,
      connectionStatus:
          connection.isEmpty ? null : ConnectionStatusX.fromString(connection),
      alertSeverity: AlertSeverityX.fromNullableString(
        json['alertSeverity'] as String?,
      ),
      activeAlertTypes: _readAlertTypes(json['activeAlertTypes']),
      lastSeenAt: readDateTimeOrNull(json, 'lastSeenAt'),
    );
  }
}

class FleetSnapshot {
  const FleetSnapshot({
    required this.timestamp,
    required this.summary,
    required this.drones,
    required this.activeAlerts,
  });

  final DateTime timestamp;
  final FleetSummary summary;
  final List<FleetDroneState> drones;
  final List<AlertModel> activeAlerts;

  factory FleetSnapshot.fromJson(Map<String, dynamic> json) {
    final timestamp = readDateTime(json, 'timestamp');
    final summaryMap = readMap(json, 'summary');

    return FleetSnapshot(
      timestamp: timestamp,
      summary: FleetSummary.fromJson({
        'timestamp': timestamp.toIso8601String(),
        ...summaryMap,
      }),
      drones:
          readMapList(json, 'drones').map(FleetDroneState.fromJson).toList(),
      activeAlerts:
          readMapList(json, 'activeAlerts').map(AlertModel.fromJson).toList(),
    );
  }
}

class FleetMapState {
  const FleetMapState({
    required this.timestamp,
    required this.drones,
  });

  final DateTime timestamp;
  final List<FleetDroneState> drones;

  factory FleetMapState.fromJson(Map<String, dynamic> json) {
    return FleetMapState(
      timestamp: readDateTime(json, 'timestamp'),
      drones:
          readMapList(json, 'drones').map(FleetDroneState.fromJson).toList(),
    );
  }
}

List<AlertType> _readAlertTypes(Object? value) {
  if (value is! List) {
    return const [];
  }

  return value
      .whereType<String>()
      .map(AlertTypeX.fromNullableString)
      .whereType<AlertType>()
      .toList();
}
