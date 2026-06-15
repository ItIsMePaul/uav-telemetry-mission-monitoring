import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../alerts/domain/alert_models.dart';
import '../../telemetry/domain/telemetry_point.dart';
import '../data/fleet_repository.dart';
import '../domain/fleet_models.dart';

const _maxPlausibleFleetJumpMps = 95.0;
const _minimumFleetJumpWindowSec = 2.0;
const _minimumFleetJumpDistanceM = 260.0;
const _recentLiveTelemetryGrace = Duration(seconds: 12);

class FleetState {
  const FleetState({
    required this.summary,
    required this.dronesById,
    required this.lastUpdatedAt,
  });

  final FleetSummary? summary;
  final Map<String, FleetDroneState> dronesById;
  final DateTime? lastUpdatedAt;

  factory FleetState.initial() {
    return const FleetState(
      summary: null,
      dronesById: {},
      lastUpdatedAt: null,
    );
  }
}

final fleetProvider =
    AsyncNotifierProvider<FleetNotifier, FleetState>(FleetNotifier.new);

class FleetNotifier extends AsyncNotifier<FleetState> {
  final Map<String, DateTime> _liveTelemetryReceivedAtByDrone = {};

  @override
  Future<FleetState> build() async {
    return _load();
  }

  Future<void> refreshFleet() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_load);
  }

  Future<void> refreshSummary() async {
    try {
      final summary = await ref.read(fleetRepositoryProvider).getSummary();
      final current = state.valueOrNull;
      if (current == null) {
        return;
      }

      state = AsyncData(
        FleetState(
          summary: _summaryAt(summary, summary.timestamp),
          dronesById: current.dronesById,
          lastUpdatedAt: current.lastUpdatedAt,
        ),
      );
    } catch (_) {
      // Keep the current dashboard state if this lightweight refresh fails.
    }
  }

  Future<FleetState> _load() async {
    final repository = ref.watch(fleetRepositoryProvider);
    final summary = await repository.getSummary();
    final mapState = await repository.getMapState();
    final dronesById = {
      for (final drone in mapState.drones) drone.droneId: drone,
    };

    return FleetState(
      summary: _summaryAt(summary, mapState.timestamp),
      dronesById: dronesById,
      lastUpdatedAt: mapState.timestamp,
    );
  }

  void applyFleetSnapshot(FleetSnapshot snapshot) {
    final current = state.valueOrNull ?? FleetState.initial();
    final drones = <String, FleetDroneState>{};

    for (final incoming in snapshot.drones) {
      final existing = current.dronesById[incoming.droneId];
      final liveReceivedAt =
          _liveTelemetryReceivedAtByDrone[incoming.droneId];

      if (_wouldDowngradeRecentLiveTelemetry(
        existing: existing,
        incoming: incoming,
        liveReceivedAt: liveReceivedAt,
      )) {
        drones[incoming.droneId] = _keepCurrentPosition(existing!, incoming);
        continue;
      }

      drones[incoming.droneId] = _isPlausibleFleetUpdate(existing, incoming)
          ? incoming
          : _keepCurrentPosition(existing!, incoming);
    }

    state = AsyncData(
      FleetState(
        summary: _summaryAt(snapshot.summary, snapshot.timestamp),
        dronesById: drones,
        lastUpdatedAt: snapshot.timestamp,
      ),
    );
  }

  void applyTelemetry(TelemetryPoint point) {
    final current = state.valueOrNull ?? FleetState.initial();
    final drones = Map<String, FleetDroneState>.from(current.dronesById);
    final existing = drones[point.droneId];
    final receivedAt = DateTime.now().toUtc();

    if (!_isPlausibleTelemetryUpdate(existing, point, receivedAt)) {
      return;
    }

    _liveTelemetryReceivedAtByDrone[point.droneId] = DateTime.now();

    drones[point.droneId] = FleetDroneState(
      droneId: point.droneId,
      callsign: existing?.callsign ?? point.droneId,
      typeCode: existing?.typeCode ?? 'UNKNOWN',
      missionId: point.missionId,
      lat: point.lat,
      lon: point.lon,
      altitudeM: point.altitudeM,
      speedMps: point.speedMps,
      headingDeg: point.headingDeg,
      batteryPct: point.batteryPct,
      signalQualityPct: point.signalQualityPct,
      connectionStatus: point.connectionStatus,
      alertSeverity: existing?.alertSeverity,
      activeAlertTypes: existing?.activeAlertTypes ?? const [],
      lastSeenAt: receivedAt,
    );

    state = AsyncData(
      FleetState(
        summary: _summaryAt(current.summary, receivedAt),
        dronesById: drones,
        lastUpdatedAt: receivedAt,
      ),
    );
  }

  void markDroneOffline(String droneId) {
    final current = state.valueOrNull;
    if (current == null) {
      return;
    }

    final existing = current.dronesById[droneId];
    if (existing == null) {
      return;
    }

    _liveTelemetryReceivedAtByDrone.remove(droneId);

    final drones = Map<String, FleetDroneState>.from(current.dronesById);
    drones[droneId] = FleetDroneState(
      droneId: existing.droneId,
      callsign: existing.callsign,
      typeCode: existing.typeCode,
      missionId: existing.missionId,
      lat: existing.lat,
      lon: existing.lon,
      altitudeM: existing.altitudeM,
      speedMps: existing.speedMps,
      headingDeg: existing.headingDeg,
      batteryPct: existing.batteryPct,
      signalQualityPct: existing.signalQualityPct,
      connectionStatus: ConnectionStatus.lost,
      alertSeverity: null,
      activeAlertTypes: const [],
      lastSeenAt: existing.lastSeenAt,
    );

    final wasOnline = existing.connectionStatus != ConnectionStatus.lost;
    final previousSummary = current.summary;
    final summary = wasOnline && previousSummary != null
        ? previousSummary.copyWith(
            activeDrones: math.max(
              0,
              previousSummary.activeDrones - 1,
            ),
            offlineDrones: math.min(
              previousSummary.totalDrones,
              previousSummary.offlineDrones + 1,
            ),
          )
        : previousSummary;

    state = AsyncData(
      FleetState(
        summary: summary,
        dronesById: drones,
        lastUpdatedAt: current.lastUpdatedAt,
      ),
    );
  }

  void replaceActiveAlertState(List<AlertModel> activeAlerts) {
    final current = state.valueOrNull ?? FleetState.initial();
    final drones = Map<String, FleetDroneState>.from(current.dronesById);
    final alertsByDrone = <String, List<AlertModel>>{};

    for (final alert in activeAlerts) {
      alertsByDrone.putIfAbsent(alert.droneId, () => []).add(alert);
    }

    for (final entry in current.dronesById.entries) {
      final droneAlerts = alertsByDrone[entry.key] ?? const <AlertModel>[];
      final existing = entry.value;
      drones[entry.key] = FleetDroneState(
        droneId: existing.droneId,
        callsign: existing.callsign,
        typeCode: existing.typeCode,
        missionId: existing.missionId,
        lat: existing.lat,
        lon: existing.lon,
        altitudeM: existing.altitudeM,
        speedMps: existing.speedMps,
        headingDeg: existing.headingDeg,
        batteryPct: existing.batteryPct,
        signalQualityPct: existing.signalQualityPct,
        connectionStatus: existing.connectionStatus,
        alertSeverity: _highestSeverity(
          droneAlerts.map((alert) => alert.severity),
        ),
        activeAlertTypes: [
          for (final type in droneAlerts.map((alert) => alert.type).toSet())
            type,
        ],
        lastSeenAt: existing.lastSeenAt,
      );
    }

    final summary = current.summary?.copyWith(
      warningAlerts: activeAlerts
          .where((alert) => alert.severity == AlertSeverity.warning)
          .length,
      criticalAlerts: activeAlerts
          .where((alert) => alert.severity == AlertSeverity.critical)
          .length,
    );

    state = AsyncData(
      FleetState(
        summary: summary,
        dronesById: drones,
        lastUpdatedAt: current.lastUpdatedAt,
      ),
    );
  }
}

bool _wouldDowngradeRecentLiveTelemetry({
  required FleetDroneState? existing,
  required FleetDroneState incoming,
  required DateTime? liveReceivedAt,
}) {
  if (existing == null || liveReceivedAt == null) {
    return false;
  }
  if (existing.connectionStatus == ConnectionStatus.lost ||
      incoming.connectionStatus != ConnectionStatus.lost) {
    return false;
  }

  return DateTime.now().difference(liveReceivedAt) <=
      _recentLiveTelemetryGrace;
}

FleetSummary? _summaryAt(
  FleetSummary? summary,
  DateTime timestamp,
) {
  if (summary == null) {
    return null;
  }

  return summary.copyWith(
    timestamp: timestamp,
  );
}

AlertSeverity? _highestSeverity(Iterable<AlertSeverity> severities) {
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

bool _isPlausibleFleetUpdate(
  FleetDroneState? previous,
  FleetDroneState next,
) {
  if (previous == null || previous.missionId != next.missionId) {
    return true;
  }

  return _isPlausiblePositionJump(
    previousLat: previous.lat,
    previousLon: previous.lon,
    previousTimestamp: previous.lastSeenAt,
    nextLat: next.lat,
    nextLon: next.lon,
    nextTimestamp: next.lastSeenAt,
  );
}

bool _isPlausibleTelemetryUpdate(
  FleetDroneState? previous,
  TelemetryPoint next,
  DateTime receivedAt,
) {
  if (previous == null || previous.missionId != next.missionId) {
    return true;
  }

  return _isPlausiblePositionJump(
    previousLat: previous.lat,
    previousLon: previous.lon,
    previousTimestamp: previous.lastSeenAt,
    nextLat: next.lat,
    nextLon: next.lon,
    nextTimestamp: receivedAt,
  );
}

bool _isPlausiblePositionJump({
  required double? previousLat,
  required double? previousLon,
  required DateTime? previousTimestamp,
  required double? nextLat,
  required double? nextLon,
  required DateTime? nextTimestamp,
}) {
  if (previousLat == null ||
      previousLon == null ||
      nextLat == null ||
      nextLon == null) {
    return true;
  }

  if (previousTimestamp == null || nextTimestamp == null) {
    return previousTimestamp == null;
  }

  final elapsedSec =
      nextTimestamp.difference(previousTimestamp).inMilliseconds / 1000;
  if (elapsedSec < 0) {
    return false;
  }

  final distanceM = _distanceMeters(previousLat, previousLon, nextLat, nextLon);
  if (elapsedSec == 0) {
    return distanceM == 0;
  }

  final boundedElapsedSec = elapsedSec < _minimumFleetJumpWindowSec
      ? _minimumFleetJumpWindowSec
      : elapsedSec;
  final allowedM = _minimumFleetJumpDistanceM +
      _maxPlausibleFleetJumpMps * boundedElapsedSec;
  return distanceM <= allowedM;
}

FleetDroneState _keepCurrentPosition(
  FleetDroneState existing,
  FleetDroneState incoming,
) {
  final incomingIsCurrent = _isSameOrNewer(
    existing.lastSeenAt,
    incoming.lastSeenAt,
  );

  // Keep stale marker coordinates, but still accept metadata updates.
  return FleetDroneState(
    droneId: incoming.droneId,
    callsign: incoming.callsign,
    typeCode: incoming.typeCode,
    missionId: incomingIsCurrent
        ? incoming.missionId ?? existing.missionId
        : existing.missionId,
    lat: existing.lat,
    lon: existing.lon,
    altitudeM: incomingIsCurrent
        ? incoming.altitudeM ?? existing.altitudeM
        : existing.altitudeM,
    speedMps: incomingIsCurrent
        ? incoming.speedMps ?? existing.speedMps
        : existing.speedMps,
    headingDeg: incomingIsCurrent
        ? incoming.headingDeg ?? existing.headingDeg
        : existing.headingDeg,
    batteryPct: incomingIsCurrent
        ? incoming.batteryPct ?? existing.batteryPct
        : existing.batteryPct,
    signalQualityPct: incomingIsCurrent
        ? incoming.signalQualityPct ?? existing.signalQualityPct
        : existing.signalQualityPct,
    connectionStatus: incomingIsCurrent
        ? incoming.connectionStatus ?? existing.connectionStatus
        : existing.connectionStatus,
    alertSeverity: incoming.alertSeverity,
    activeAlertTypes: incoming.activeAlertTypes,
    lastSeenAt: incomingIsCurrent
        ? incoming.lastSeenAt ?? existing.lastSeenAt
        : existing.lastSeenAt,
  );
}

bool _isSameOrNewer(DateTime? existing, DateTime? incoming) {
  if (incoming == null) return false;
  if (existing == null) return true;
  return !incoming.isBefore(existing);
}

double _distanceMeters(
  double startLat,
  double startLon,
  double endLat,
  double endLon,
) {
  const earthRadiusM = 6371000.0;
  final lat1 = _degToRad(startLat);
  final lat2 = _degToRad(endLat);
  final deltaLat = _degToRad(endLat - startLat);
  final deltaLon = _degToRad(endLon - startLon);
  final a = _sinSquared(deltaLat / 2) +
      math.cos(lat1) * math.cos(lat2) * _sinSquared(deltaLon / 2);
  final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return earthRadiusM * c;
}

double _degToRad(double value) => value * math.pi / 180;

double _sinSquared(double value) {
  final sinValue = math.sin(value);
  return sinValue * sinValue;
}
