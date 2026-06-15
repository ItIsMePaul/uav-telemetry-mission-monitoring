import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/alerts_repository.dart';
import '../domain/alert_models.dart';

class AlertsState {
  const AlertsState({
    required this.isLoading,
    required this.error,
    required this.activeAlerts,
  });

  final bool isLoading;
  final String? error;
  final List<AlertModel> activeAlerts;

  factory AlertsState.initial() {
    return const AlertsState(
      isLoading: false,
      error: null,
      activeAlerts: [],
    );
  }
}

final alertsProvider =
    NotifierProvider<AlertsNotifier, AlertsState>(AlertsNotifier.new);

class AlertsNotifier extends Notifier<AlertsState> {
  @override
  AlertsState build() {
    return AlertsState.initial();
  }

  Future<void> refreshActiveAlerts() async {
    state = AlertsState(
      isLoading: true,
      error: null,
      activeAlerts: state.activeAlerts,
    );

    try {
      final alerts =
          await ref.read(alertsRepositoryProvider).getActiveFleetAlerts();
      state = AlertsState(
        isLoading: false,
        error: null,
        activeAlerts: _normalizedActiveAlerts(alerts),
      );
    } catch (error) {
      state = AlertsState(
        isLoading: false,
        error: error.toString(),
        activeAlerts: state.activeAlerts,
      );
    }
  }

  void addAlert(AlertModel alert) {
    if (alert.resolved) return;

    state = AlertsState(
      isLoading: false,
      error: null,
      activeAlerts: _normalizedActiveAlerts([...state.activeAlerts, alert]),
    );
  }

  void replaceActiveAlerts(List<AlertModel> alerts) {
    state = AlertsState(
      isLoading: false,
      error: null,
      activeAlerts: _normalizedActiveAlerts(alerts),
    );
  }

  Future<void> resolveAlert(String alertId) async {
    await ref.read(alertsRepositoryProvider).resolveAlert(alertId);
    markResolved(alertId);
  }

  void markResolved(String alertId) {
    state = AlertsState(
      isLoading: false,
      error: null,
      activeAlerts:
          state.activeAlerts.where((alert) => alert.id != alertId).toList(),
    );
  }

  List<AlertModel> alertsForDrone(String droneId) {
    return state.activeAlerts
        .where((alert) => alert.droneId == droneId)
        .toList();
  }
}

List<AlertModel> _normalizedActiveAlerts(List<AlertModel> alerts) {
  final byId = <String, AlertModel>{};

  for (final alert in alerts) {
    if (!alert.resolved) {
      byId[alert.id] = alert;
    }
  }

  final items = byId.values.toList();
  items.sort((left, right) {
    final severityCompare =
        _severityRank(right.severity) - _severityRank(left.severity);
    if (severityCompare != 0) {
      return severityCompare;
    }
    return right.timestamp.compareTo(left.timestamp);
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
