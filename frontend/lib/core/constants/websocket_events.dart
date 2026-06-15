class WebSocketEvents {
  const WebSocketEvents._();

  static const telemetryUpdate = 'telemetry.update';
  static const fleetSnapshot = 'fleet.snapshot';
  static const alertCreated = 'alert.created';
  static const alertResolved = 'alert.resolved';
  static const droneStatus = 'drone.status';
  static const missionStatus = 'mission.status';
  static const fleetMissionStatus = 'fleet-mission.status';
}
