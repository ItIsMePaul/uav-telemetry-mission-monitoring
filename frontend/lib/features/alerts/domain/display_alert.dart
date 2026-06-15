import '../../fleet/domain/fleet_models.dart';
import 'alert_models.dart';

class DisplayAlert {
  const DisplayAlert(this.alert, {required this.canResolve});

  final AlertModel alert;
  final bool canResolve;
}

List<DisplayAlert> buildDisplayAlerts(
  List<AlertModel> activeAlerts,
  Iterable<FleetDroneState> _,
) {
  final items = [
    for (final alert in activeAlerts) DisplayAlert(alert, canResolve: true),
  ];

  items.sort((left, right) {
    final severityCompare = _severityRank(right.alert.severity) -
        _severityRank(left.alert.severity);
    if (severityCompare != 0) {
      return severityCompare;
    }
    return right.alert.timestamp.compareTo(left.alert.timestamp);
  });

  return items;
}

int _severityRank(AlertSeverity severity) {
  return switch (severity) {
    AlertSeverity.critical => 3,
    AlertSeverity.warning => 2,
    AlertSeverity.info => 1,
  };
}
