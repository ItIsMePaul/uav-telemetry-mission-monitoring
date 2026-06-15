import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../alerts/domain/alert_models.dart';
import '../../telemetry/domain/telemetry_point.dart';
import '../data/missions_repository.dart';
import '../domain/mission_models.dart';

const _maxLiveMissionTelemetryPoints = 5000;

final missionsProvider =
    AsyncNotifierProvider<MissionsNotifier, List<MissionSummary>>(
  MissionsNotifier.new,
);

final activeMissionDetailsTrackerProvider =
    Provider<ActiveMissionDetailsTracker>(
  (ref) => ActiveMissionDetailsTracker(),
);

class ActiveMissionDetailsTracker {
  String? missionId;
}

class MissionsNotifier extends AsyncNotifier<List<MissionSummary>> {
  final Set<String> _refreshingMissingMissionIds = {};

  @override
  Future<List<MissionSummary>> build() {
    return ref.watch(missionsRepositoryProvider).getMissions();
  }

  Future<void> refreshMissions({bool showLoading = true}) async {
    if (showLoading) {
      state = const AsyncLoading();
    }
    state = await AsyncValue.guard(
      () => ref.read(missionsRepositoryProvider).getMissions(),
    );
  }

  void applyMissionStatus(MissionStatusUpdate update) {
    final current = state.valueOrNull;
    if (current == null) {
      Future<void>.microtask(() => refreshMissions());
      return;
    }

    var matched = false;
    final next = [
      for (final mission in current)
        if (mission.id == update.missionId)
          _missionWithStatus(mission, update)
        else
          mission,
    ];
    matched = current.any((mission) => mission.id == update.missionId);

    if (!matched) {
      Future<void>.microtask(() => refreshMissions());
      return;
    }

    state = AsyncData(next);
  }

  void applyTelemetry(TelemetryPoint point) {
    final current = state.valueOrNull;
    if (current == null) {
      _refreshMissingMission(point.missionId);
      return;
    }

    var matched = false;
    final next = [
      for (final mission in current)
        if (mission.id == point.missionId)
          _missionWithLiveTelemetry(mission, point)
        else
          mission,
    ];
    matched = current.any((mission) => mission.id == point.missionId);

    if (!matched) {
      _refreshMissingMission(point.missionId);
      return;
    }

    state = AsyncData(next);
  }

  void applyAlertCreated(AlertModel alert) {
    final current = state.valueOrNull;
    if (current == null) {
      _refreshMissingMission(alert.missionId);
      return;
    }

    var matched = false;
    final next = [
      for (final mission in current)
        if (mission.id == alert.missionId)
          mission.copyWith(alertCount: mission.alertCount + 1)
        else
          mission,
    ];
    matched = current.any((mission) => mission.id == alert.missionId);

    if (!matched) {
      _refreshMissingMission(alert.missionId);
      return;
    }

    state = AsyncData(next);
  }

  void _refreshMissingMission(String missionId) {
    if (!_refreshingMissingMissionIds.add(missionId)) {
      return;
    }

    Future<void>.microtask(() async {
      await refreshMissions(showLoading: false);
      _refreshingMissingMissionIds.remove(missionId);
    });
  }
}

class MissionDetailsState {
  const MissionDetailsState({
    required this.mission,
    required this.telemetryPoints,
    required this.alerts,
  });

  final MissionSummary mission;
  final List<TelemetryPoint> telemetryPoints;
  final List<AlertModel> alerts;

  MissionStats get stats {
    if (telemetryPoints.isEmpty) {
      return const MissionStats(
        durationSec: 0,
        avgSpeedMps: 0,
        maxSpeedMps: 0,
        maxAltitudeM: 0,
        minBatteryPct: 0,
      );
    }

    final start = telemetryPoints.first.timestamp;
    final end = telemetryPoints.last.timestamp;
    final speedTotal = telemetryPoints.fold<double>(
      0,
      (sum, point) => sum + point.speedMps,
    );
    return MissionStats(
      durationSec: end.difference(start).inSeconds.abs(),
      avgSpeedMps: speedTotal / telemetryPoints.length,
      maxSpeedMps: telemetryPoints.map((p) => p.speedMps).reduce(
            (a, b) => a > b ? a : b,
          ),
      maxAltitudeM: telemetryPoints.map((p) => p.altitudeM).reduce(
            (a, b) => a > b ? a : b,
          ),
      minBatteryPct: telemetryPoints.map((p) => p.batteryPct).reduce(
            (a, b) => a < b ? a : b,
          ),
    );
  }
}

final missionDetailsProvider = AsyncNotifierProvider.family<
    MissionDetailsNotifier, MissionDetailsState, String>(
  MissionDetailsNotifier.new,
);

class MissionDetailsNotifier
    extends FamilyAsyncNotifier<MissionDetailsState, String> {
  @override
  Future<MissionDetailsState> build(String arg) async {
    final repository = ref.watch(missionsRepositoryProvider);
    final mission = await repository.getMission(arg);
    final telemetry = await repository.getMissionTelemetry(arg);
    final alerts = await repository.getMissionAlerts(arg);
    return MissionDetailsState(
      mission: mission,
      telemetryPoints: telemetry,
      alerts: alerts,
    );
  }

  void applyMissionStatus(MissionStatusUpdate update) {
    final current = state.valueOrNull;
    if (current == null || current.mission.id != update.missionId) {
      return;
    }

    state = AsyncData(
      MissionDetailsState(
        mission: _missionWithStatus(current.mission, update),
        telemetryPoints: current.telemetryPoints,
        alerts: current.alerts,
      ),
    );
  }

  void applyTelemetry(TelemetryPoint point) {
    final current = state.valueOrNull;
    if (current == null || current.mission.id != point.missionId) {
      return;
    }

    final points = _appendLiveTelemetry(current.telemetryPoints, point);
    state = AsyncData(
      MissionDetailsState(
        mission: _missionWithLiveTelemetry(current.mission, point),
        telemetryPoints: points,
        alerts: current.alerts,
      ),
    );
  }

  void applyAlertCreated(AlertModel alert) {
    final current = state.valueOrNull;
    if (current == null || current.mission.id != alert.missionId) {
      return;
    }

    if (current.alerts.any((existing) => existing.id == alert.id)) {
      return;
    }

    state = AsyncData(
      MissionDetailsState(
        mission: current.mission.copyWith(
          alertCount: current.mission.alertCount + 1,
        ),
        telemetryPoints: current.telemetryPoints,
        alerts: [alert, ...current.alerts],
      ),
    );
  }
}

MissionSummary _missionWithStatus(
  MissionSummary mission,
  MissionStatusUpdate update,
) {
  return mission.copyWith(
    status: update.status,
    startTime: update.status == MissionStatus.running
        ? mission.startTime ?? update.timestamp
        : mission.startTime,
    endTime: _isTerminal(update.status) ? update.timestamp : mission.endTime,
  );
}

bool _isTerminal(MissionStatus status) {
  return status == MissionStatus.completed ||
      status == MissionStatus.aborted ||
      status == MissionStatus.failed;
}

MissionSummary _missionWithLiveTelemetry(
  MissionSummary mission,
  TelemetryPoint point,
) {
  return mission.copyWith(
    status: mission.status == MissionStatus.created
        ? MissionStatus.running
        : mission.status,
    startTime: mission.startTime ?? point.timestamp,
  );
}

List<TelemetryPoint> _appendLiveTelemetry(
  List<TelemetryPoint> points,
  TelemetryPoint point,
) {
  if (points.any((existing) => existing.timestamp == point.timestamp)) {
    return points;
  }

  if (points.isNotEmpty && point.timestamp.isBefore(points.last.timestamp)) {
    return points;
  }

  final next = [...points, point];
  if (next.length <= _maxLiveMissionTelemetryPoints) {
    return next;
  }

  return next.sublist(next.length - _maxLiveMissionTelemetryPoints);
}
