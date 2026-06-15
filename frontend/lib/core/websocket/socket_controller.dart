import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../features/alerts/application/alerts_provider.dart';
import '../../features/alerts/domain/alert_models.dart';
import '../../features/fleet/application/fleet_provider.dart';
import '../../features/fleet/domain/fleet_models.dart';
import '../../features/missions/application/missions_provider.dart';
import '../../features/missions/domain/mission_models.dart';
import '../../features/settings/application/settings_provider.dart';
import '../../features/telemetry/application/telemetry_live_provider.dart';
import '../../features/telemetry/domain/telemetry_point.dart';
import '../constants/websocket_events.dart';

enum SocketConnectionPhase { disconnected, connecting, connected, error }

class SocketConnectionState {
  const SocketConnectionState({
    required this.phase,
    this.error,
  });

  final SocketConnectionPhase phase;
  final String? error;

  factory SocketConnectionState.disconnected() {
    return const SocketConnectionState(
      phase: SocketConnectionPhase.disconnected,
    );
  }
}

final socketControllerProvider =
    NotifierProvider<SocketController, SocketConnectionState>(
  SocketController.new,
);

class SocketController extends Notifier<SocketConnectionState> {
  io.Socket? _socket;

  @override
  SocketConnectionState build() {
    ref.onDispose(() {
      _socket?.disconnect();
      _socket?.dispose();
      _socket = null;
    });
    return SocketConnectionState.disconnected();
  }

  void connect() {
    final settings = ref.read(settingsProvider);
    disconnect();

    state = const SocketConnectionState(
      phase: SocketConnectionPhase.connecting,
    );

    _socket = io.io(
      settings.websocketUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .build(),
    );

    _socket!
      ..onConnect((_) {
        state = const SocketConnectionState(
          phase: SocketConnectionPhase.connected,
        );
      })
      ..onDisconnect((_) {
        state = SocketConnectionState.disconnected();
      })
      ..onConnectError((error) {
        state = SocketConnectionState(
          phase: SocketConnectionPhase.error,
          error: error.toString(),
        );
      })
      ..onError((error) {
        state = SocketConnectionState(
          phase: SocketConnectionPhase.error,
          error: error.toString(),
        );
      })
      ..on(WebSocketEvents.telemetryUpdate, _handleTelemetryUpdate)
      ..on(WebSocketEvents.fleetSnapshot, _handleFleetSnapshot)
      ..on(WebSocketEvents.alertCreated, _handleAlertCreated)
      ..on(WebSocketEvents.alertResolved, _handleAlertResolved)
      ..on(WebSocketEvents.missionStatus, _handleMissionStatus)
      ..on(WebSocketEvents.fleetMissionStatus, _handleFleetMissionStatus)
      ..connect();
  }

  void disconnect() {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    state = SocketConnectionState.disconnected();
  }

  void _handleTelemetryUpdate(dynamic data) {
    if (data is! Map) return;
    final payload = Map<String, dynamic>.from(data);
    final rawTelemetry = payload['telemetry'];
    if (rawTelemetry is! Map) return;

    final telemetry = TelemetryPoint.fromJson(
      Map<String, dynamic>.from(rawTelemetry),
    );
    final accepted =
        ref.read(telemetryLiveProvider.notifier).onTelemetryUpdate(telemetry);
    if (!accepted) return;

    ref.read(fleetProvider.notifier).applyTelemetry(telemetry);
    ref.read(missionsProvider.notifier).applyTelemetry(telemetry);
    _syncActiveMissionTelemetry(telemetry);
  }

  void _handleFleetSnapshot(dynamic data) {
    if (data is! Map) return;
    final snapshot = FleetSnapshot.fromJson(Map<String, dynamic>.from(data));
    ref.read(alertsProvider.notifier).replaceActiveAlerts(snapshot.activeAlerts);
    ref.read(fleetProvider.notifier).applyFleetSnapshot(snapshot);
    ref.read(fleetProvider.notifier).replaceActiveAlertState(
          snapshot.activeAlerts,
        );
  }

  void _handleAlertCreated(dynamic data) {
    if (data is! Map) return;
    final payload = Map<String, dynamic>.from(data);
    final rawAlert = payload['alert'];
    if (rawAlert is! Map) return;

    final alert = AlertModel.fromJson(Map<String, dynamic>.from(rawAlert));
    ref.read(alertsProvider.notifier).addAlert(alert);
    ref.read(missionsProvider.notifier).applyAlertCreated(alert);
    _syncActiveMissionAlert(alert);
    _syncFleetActiveAlerts();
  }

  void _handleAlertResolved(dynamic data) {
    if (data is! Map) return;
    final payload = Map<String, dynamic>.from(data);
    final alertId = payload['alertId'];
    if (alertId is! String || alertId.isEmpty) return;

    ref.read(alertsProvider.notifier).markResolved(alertId);
    _syncFleetActiveAlerts();
  }

  void _syncFleetActiveAlerts() {
    final alerts = ref.read(alertsProvider).activeAlerts;
    ref
        .read(fleetProvider.notifier)
        .replaceActiveAlertState(alerts);
  }

  void _syncActiveMissionTelemetry(TelemetryPoint telemetry) {
    final activeMissionId =
        ref.read(activeMissionDetailsTrackerProvider).missionId;
    if (activeMissionId == null || activeMissionId != telemetry.missionId) {
      return;
    }

    ref
        .read(missionDetailsProvider(activeMissionId).notifier)
        .applyTelemetry(telemetry);
  }

  void _syncActiveMissionAlert(AlertModel alert) {
    final activeMissionId =
        ref.read(activeMissionDetailsTrackerProvider).missionId;
    if (activeMissionId == null || activeMissionId != alert.missionId) {
      return;
    }

    ref
        .read(missionDetailsProvider(activeMissionId).notifier)
        .applyAlertCreated(alert);
  }

  void _handleMissionStatus(dynamic data) {
    if (data is! Map) return;
    final update = MissionStatusUpdate.fromJson(
      Map<String, dynamic>.from(data),
    );
    if (update.missionId.isEmpty) return;

    ref.read(missionsProvider.notifier).applyMissionStatus(update);
    _syncActiveMissionStatus(update);
    ref.read(fleetProvider.notifier).refreshSummary();
  }

  void _handleFleetMissionStatus(dynamic data) {
    if (data is! Map) return;
    ref.read(missionsProvider.notifier).refreshMissions();
    ref.read(fleetProvider.notifier).refreshSummary();
  }

  void _syncActiveMissionStatus(MissionStatusUpdate update) {
    final activeMissionId =
        ref.read(activeMissionDetailsTrackerProvider).missionId;
    if (activeMissionId == null || activeMissionId != update.missionId) {
      return;
    }

    ref
        .read(missionDetailsProvider(activeMissionId).notifier)
        .applyMissionStatus(update);
  }
}
