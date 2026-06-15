import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uav_telemetry_frontend/features/alerts/application/alerts_provider.dart';
import 'package:uav_telemetry_frontend/features/alerts/domain/alert_models.dart';

void main() {
  test('AlertsNotifier deduplicates live alerts by id', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final alert = AlertModel(
      id: 'alert-001',
      missionId: 'mission-001',
      droneId: 'uav-001',
      type: AlertType.lowSignal,
      severity: AlertSeverity.warning,
      message: 'Low signal',
      timestamp: DateTime.utc(2026, 6, 3, 14, 20),
      resolved: false,
    );

    final notifier = container.read(alertsProvider.notifier);
    notifier.addAlert(alert);
    notifier.addAlert(alert);

    expect(container.read(alertsProvider).activeAlerts, hasLength(1));
  });

  test('AlertsNotifier replaces snapshot active alerts', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final first = AlertModel(
      id: 'alert-001',
      missionId: 'mission-001',
      droneId: 'uav-001',
      type: AlertType.lowBattery,
      severity: AlertSeverity.warning,
      message: 'Low battery',
      timestamp: DateTime.utc(2026, 6, 3, 14, 20),
      resolved: false,
    );
    final second = AlertModel(
      id: 'alert-002',
      missionId: 'mission-001',
      droneId: 'uav-002',
      type: AlertType.criticalBattery,
      severity: AlertSeverity.critical,
      message: 'Critical battery',
      timestamp: DateTime.utc(2026, 6, 3, 14, 21),
      resolved: false,
    );

    final notifier = container.read(alertsProvider.notifier);
    notifier.addAlert(first);
    notifier.replaceActiveAlerts([second]);

    final alerts = container.read(alertsProvider).activeAlerts;
    expect(alerts, hasLength(1));
    expect(alerts.single.id, 'alert-002');
  });
}
