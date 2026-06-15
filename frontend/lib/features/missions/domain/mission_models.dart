import '../../../core/utils/json_utils.dart';

enum MissionStatus { created, running, paused, completed, failed, aborted }

extension MissionStatusX on MissionStatus {
  String get apiValue {
    return switch (this) {
      MissionStatus.created => 'CREATED',
      MissionStatus.running => 'RUNNING',
      MissionStatus.paused => 'PAUSED',
      MissionStatus.completed => 'COMPLETED',
      MissionStatus.failed => 'FAILED',
      MissionStatus.aborted => 'ABORTED',
    };
  }

  static MissionStatus fromString(String value) {
    return switch (value) {
      'CREATED' => MissionStatus.created,
      'RUNNING' => MissionStatus.running,
      'PAUSED' => MissionStatus.paused,
      'COMPLETED' => MissionStatus.completed,
      'FAILED' => MissionStatus.failed,
      'ABORTED' => MissionStatus.aborted,
      _ => MissionStatus.created,
    };
  }
}

class MissionSummary {
  const MissionSummary({
    required this.id,
    required this.droneId,
    required this.fleetMissionId,
    required this.name,
    required this.routeName,
    required this.scenarioName,
    required this.status,
    required this.startTime,
    required this.endTime,
    required this.totalDistanceM,
    required this.alertCount,
  });

  final String id;
  final String droneId;
  final String? fleetMissionId;
  final String name;
  final String? routeName;
  final String? scenarioName;
  final MissionStatus status;
  final DateTime? startTime;
  final DateTime? endTime;
  final double totalDistanceM;
  final int alertCount;

  MissionSummary copyWith({
    String? id,
    String? droneId,
    String? fleetMissionId,
    String? name,
    String? routeName,
    String? scenarioName,
    MissionStatus? status,
    DateTime? startTime,
    DateTime? endTime,
    double? totalDistanceM,
    int? alertCount,
  }) {
    return MissionSummary(
      id: id ?? this.id,
      droneId: droneId ?? this.droneId,
      fleetMissionId: fleetMissionId ?? this.fleetMissionId,
      name: name ?? this.name,
      routeName: routeName ?? this.routeName,
      scenarioName: scenarioName ?? this.scenarioName,
      status: status ?? this.status,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      totalDistanceM: totalDistanceM ?? this.totalDistanceM,
      alertCount: alertCount ?? this.alertCount,
    );
  }

  factory MissionSummary.fromJson(Map<String, dynamic> json) {
    return MissionSummary(
      id: readString(json, 'id'),
      droneId: readString(json, 'droneId'),
      fleetMissionId: json['fleetMissionId'] as String?,
      name: readString(json, 'name', readString(json, 'id')),
      routeName: json['routeName'] as String?,
      scenarioName: json['scenarioName'] as String?,
      status: MissionStatusX.fromString(readString(json, 'status')),
      startTime: readDateTimeOrNull(json, 'startTime'),
      endTime: readDateTimeOrNull(json, 'endTime'),
      totalDistanceM: readDouble(json, 'totalDistanceM'),
      alertCount: readInt(json, 'alertCount'),
    );
  }
}

class MissionStatusUpdate {
  const MissionStatusUpdate({
    required this.missionId,
    required this.droneId,
    required this.status,
    required this.timestamp,
  });

  final String missionId;
  final String droneId;
  final MissionStatus status;
  final DateTime timestamp;

  factory MissionStatusUpdate.fromJson(Map<String, dynamic> json) {
    return MissionStatusUpdate(
      missionId: readString(json, 'missionId'),
      droneId: readString(json, 'droneId'),
      status: MissionStatusX.fromString(readString(json, 'status')),
      timestamp: readDateTime(json, 'timestamp'),
    );
  }
}

class MissionStats {
  const MissionStats({
    required this.durationSec,
    required this.avgSpeedMps,
    required this.maxSpeedMps,
    required this.maxAltitudeM,
    required this.minBatteryPct,
  });

  final int durationSec;
  final double avgSpeedMps;
  final double maxSpeedMps;
  final double maxAltitudeM;
  final double minBatteryPct;
}
