import '../../../core/utils/json_utils.dart';

class DroneTypeProfile {
  const DroneTypeProfile({
    required this.code,
    required this.displayName,
    required this.platformClass,
    required this.description,
    required this.limits,
    required this.battery,
    required this.alertThresholds,
  });

  final String code;
  final String displayName;
  final String platformClass;
  final String? description;
  final Map<String, dynamic> limits;
  final Map<String, dynamic> battery;
  final Map<String, dynamic> alertThresholds;

  factory DroneTypeProfile.fromJson(Map<String, dynamic> json) {
    return DroneTypeProfile(
      code: readString(json, 'code'),
      displayName: readString(json, 'displayName'),
      platformClass: readString(json, 'platformClass'),
      description: json['description'] as String?,
      limits: readMap(json, 'limits'),
      battery: readMap(json, 'battery'),
      alertThresholds: readMap(json, 'alertThresholds'),
    );
  }
}
