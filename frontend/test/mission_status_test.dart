import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uav_telemetry_frontend/features/alerts/domain/alert_models.dart';
import 'package:uav_telemetry_frontend/features/missions/application/missions_provider.dart';
import 'package:uav_telemetry_frontend/features/missions/data/missions_repository.dart';
import 'package:uav_telemetry_frontend/features/missions/domain/mission_models.dart';
import 'package:uav_telemetry_frontend/features/telemetry/domain/telemetry_point.dart';

void main() {
  test('MissionStatusUpdate parses mission.status payload', () {
    final update = MissionStatusUpdate.fromJson({
      'event': 'mission.status',
      'missionId': 'mission-001',
      'droneId': 'uav-001',
      'status': 'COMPLETED',
      'timestamp': '2026-06-12T10:05:00.000Z',
    });

    expect(update.missionId, 'mission-001');
    expect(update.droneId, 'uav-001');
    expect(update.status, MissionStatus.completed);
    expect(update.timestamp.toUtc().toIso8601String(),
        '2026-06-12T10:05:00.000Z');
  });

  test('MissionsNotifier updates only matching mission status', () async {
    final repository = _FakeMissionsRepository([
      _mission('mission-001', MissionStatus.running),
      _mission('mission-002', MissionStatus.running),
    ]);
    final container = ProviderContainer(
      overrides: [
        missionsRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);

    await container.read(missionsProvider.future);
    container.read(missionsProvider.notifier).applyMissionStatus(
          MissionStatusUpdate(
            missionId: 'mission-001',
            droneId: 'uav-001',
            status: MissionStatus.completed,
            timestamp: DateTime.utc(2026, 6, 12, 10, 5),
          ),
        );

    final missions = container.read(missionsProvider).value!;
    expect(missions[0].status, MissionStatus.completed);
    expect(missions[0].endTime, DateTime.utc(2026, 6, 12, 10, 5));
    expect(missions[1].status, MissionStatus.running);
  });

  test('MissionSummary retains fleetMissionId and terminal statuses', () {
    final mission = MissionSummary.fromJson({
      'id': 'mission-001',
      'fleetMissionId': 'fleet-demo-001',
      'droneId': 'uav-001',
      'name': 'mission-001',
      'status': 'FAILED',
      'startTime': '2026-06-12T10:00:00.000Z',
      'endTime': '2026-06-12T10:04:00.000Z',
      'totalDistanceM': 0,
      'alertCount': 0,
    });

    expect(mission.fleetMissionId, 'fleet-demo-001');
    expect(mission.status, MissionStatus.failed);
    expect(
      mission.copyWith(status: MissionStatus.aborted).status,
      MissionStatus.aborted,
    );
  });
}

MissionSummary _mission(String id, MissionStatus status) {
  return MissionSummary(
    id: id,
    droneId: id == 'mission-001' ? 'uav-001' : 'uav-002',
    fleetMissionId: 'fleet-demo-001',
    name: id,
    routeName: null,
    scenarioName: 'MULTI_DRONE_RANDOM',
    status: status,
    startTime: DateTime.utc(2026, 6, 12, 10),
    endTime: null,
    totalDistanceM: 0,
    alertCount: 0,
  );
}

class _FakeMissionsRepository extends MissionsRepository {
  _FakeMissionsRepository(this._missions) : super(Dio());

  final List<MissionSummary> _missions;

  @override
  Future<List<MissionSummary>> getMissions({
    String? droneId,
    MissionStatus? status,
  }) async {
    return _missions;
  }

  @override
  Future<MissionSummary> getMission(String missionId) async {
    return _missions.firstWhere((mission) => mission.id == missionId);
  }

  @override
  Future<List<TelemetryPoint>> getMissionTelemetry(String missionId) async {
    return const [];
  }

  @override
  Future<List<AlertModel>> getMissionAlerts(String missionId) async {
    return const [];
  }
}
