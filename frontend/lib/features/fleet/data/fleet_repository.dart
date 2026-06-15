import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_paths.dart';
import '../../../core/network/dio_client.dart';
import '../domain/fleet_models.dart';

final fleetRepositoryProvider = Provider<FleetRepository>((ref) {
  return FleetRepository(ref.watch(dioProvider));
});

class FleetRepository {
  const FleetRepository(this._dio);

  final Dio _dio;

  Future<FleetSummary> getSummary() async {
    final response = await _dio.get(ApiPaths.fleetSummary);
    return FleetSummary.fromJson(Map<String, dynamic>.from(response.data));
  }

  Future<FleetMapState> getMapState() async {
    final response = await _dio.get(ApiPaths.fleetMapState);
    return FleetMapState.fromJson(Map<String, dynamic>.from(response.data));
  }
}
