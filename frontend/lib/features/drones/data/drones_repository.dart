import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_paths.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/utils/json_utils.dart';
import '../domain/drone.dart';
import '../domain/drone_type_profile.dart';

final dronesRepositoryProvider = Provider<DronesRepository>((ref) {
  return DronesRepository(ref.watch(dioProvider));
});

class DronesRepository {
  const DronesRepository(this._dio);

  final Dio _dio;

  Future<List<Drone>> getDrones() async {
    final response = await _dio.get(ApiPaths.drones);
    final data = Map<String, dynamic>.from(response.data);
    return readMapList(data, 'items').map(Drone.fromJson).toList();
  }

  Future<List<DroneTypeProfile>> getDroneTypes() async {
    final response = await _dio.get(ApiPaths.droneTypes);
    final data = Map<String, dynamic>.from(response.data);
    return readMapList(data, 'items').map(DroneTypeProfile.fromJson).toList();
  }
}
