import '../../alerts/domain/alert_models.dart';
import 'fleet_models.dart';

AlertSeverity? effectiveFleetSeverity(FleetDroneState drone) {
  return drone.alertSeverity;
}

AlertSeverity? highestAlertSeverity(Iterable<AlertSeverity?> severities) {
  if (severities.contains(AlertSeverity.critical)) {
    return AlertSeverity.critical;
  }
  if (severities.contains(AlertSeverity.warning)) {
    return AlertSeverity.warning;
  }
  if (severities.contains(AlertSeverity.info)) {
    return AlertSeverity.info;
  }
  return null;
}
