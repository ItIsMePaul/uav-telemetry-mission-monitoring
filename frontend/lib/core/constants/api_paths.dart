class ApiPaths {
  const ApiPaths._();

  static const health = '/health';
  static const droneTypes = '/drone-types';
  static const drones = '/drones';
  static const fleetSummary = '/fleet/summary';
  static const fleetMapState = '/fleet/map-state';
  static const activeFleetAlerts = '/fleet/alerts/active';
  static const missions = '/missions';
  static const alerts = '/alerts';

  static String droneHistory(String droneId) => '/drones/$droneId/history';
  static String latestTelemetry(String droneId) => '/telemetry/latest/$droneId';
  static String mission(String missionId) => '/missions/$missionId';
  static String missionTelemetry(String missionId) {
    return '/missions/$missionId/telemetry';
  }

  static String resolveAlert(String alertId) => '/alerts/$alertId/resolve';
}
