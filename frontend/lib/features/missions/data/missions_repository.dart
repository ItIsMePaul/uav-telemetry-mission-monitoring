import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_paths.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/utils/json_utils.dart';
import '../../alerts/domain/alert_models.dart';
import '../../telemetry/domain/telemetry_point.dart';
import '../domain/mission_models.dart';

final missionsRepositoryProvider = Provider<MissionsRepository>((ref) {
  return MissionsRepository(ref.watch(dioProvider));
});

class MissionsRepository {
  const MissionsRepository(this._dio);

  final Dio _dio;

  Future<List<MissionSummary>> getMissions({
    String? droneId,
    MissionStatus? status,
  }) async {
    final response = await _dio.get(
      ApiPaths.missions,
      queryParameters: {
        if (droneId != null) 'droneId': droneId,
        if (status != null) 'status': status.apiValue,
      },
    );
    final data = Map<String, dynamic>.from(response.data);
    return readMapList(data, 'items').map(MissionSummary.fromJson).toList();
  }

  Future<MissionSummary> getMission(String missionId) async {
    final response = await _dio.get(ApiPaths.mission(missionId));
    return MissionSummary.fromJson(Map<String, dynamic>.from(response.data));
  }

  Future<List<TelemetryPoint>> getMissionTelemetry(String missionId) async {
    final response = await _dio.get(ApiPaths.missionTelemetry(missionId));
    final data = Map<String, dynamic>.from(response.data);
    return readMapList(data, 'points').map(TelemetryPoint.fromJson).toList();
  }

  Future<List<AlertModel>> getMissionAlerts(String missionId) async {
    final response = await _dio.get(
      ApiPaths.alerts,
      queryParameters: {'missionId': missionId},
    );
    final data = Map<String, dynamic>.from(response.data);
    return readMapList(data, 'items').map(AlertModel.fromJson).toList();
  }
}
