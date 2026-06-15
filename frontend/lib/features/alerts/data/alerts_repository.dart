import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_paths.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/utils/json_utils.dart';
import '../domain/alert_models.dart';

final alertsRepositoryProvider = Provider<AlertsRepository>((ref) {
  return AlertsRepository(ref.watch(dioProvider));
});

class AlertsRepository {
  const AlertsRepository(this._dio);

  final Dio _dio;

  Future<List<AlertModel>> getActiveFleetAlerts() async {
    final response = await _dio.get(ApiPaths.activeFleetAlerts);
    final data = Map<String, dynamic>.from(response.data);
    return readMapList(data, 'items').map(AlertModel.fromJson).toList();
  }

  Future<List<AlertModel>> getAlerts({String? missionId}) async {
    final response = await _dio.get(
      ApiPaths.alerts,
      queryParameters: {
        if (missionId != null) 'missionId': missionId,
      },
    );
    final data = Map<String, dynamic>.from(response.data);
    return readMapList(data, 'items').map(AlertModel.fromJson).toList();
  }

  Future<void> resolveAlert(String alertId) async {
    await _dio.post(ApiPaths.resolveAlert(alertId));
  }
}
