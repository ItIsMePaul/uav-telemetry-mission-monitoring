import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../settings/application/settings_provider.dart';
import '../domain/telemetry_point.dart';

const _maxPlausibleJumpMps = 95.0;
const _minimumJumpWindowSec = 2.0;
const _minimumJumpDistanceM = 260.0;

class TelemetryLiveState {
  const TelemetryLiveState({
    required this.latestTelemetryByDrone,
    required this.routePointsByDrone,
  });

  final Map<String, TelemetryPoint> latestTelemetryByDrone;
  final Map<String, List<TelemetryPoint>> routePointsByDrone;

  factory TelemetryLiveState.initial() {
    return const TelemetryLiveState(
      latestTelemetryByDrone: {},
      routePointsByDrone: {},
    );
  }
}

final telemetryLiveProvider =
    NotifierProvider<TelemetryLiveNotifier, TelemetryLiveState>(
  TelemetryLiveNotifier.new,
);

class TelemetryLiveNotifier extends Notifier<TelemetryLiveState> {
  @override
  TelemetryLiveState build() {
    return TelemetryLiveState.initial();
  }

  bool onTelemetryUpdate(TelemetryPoint point) {
    final maxPoints = ref.read(settingsProvider).maxRoutePointsPerDrone;
    final latest = Map<String, TelemetryPoint>.from(
      state.latestTelemetryByDrone,
    );
    final routes = Map<String, List<TelemetryPoint>>.from(
      state.routePointsByDrone,
    );

    final previous = latest[point.droneId];
    if (!_isPlausibleNextPoint(previous, point)) {
      return false;
    }

    latest[point.droneId] = point;

    final route = previous == null || previous.missionId != point.missionId
        ? <TelemetryPoint>[]
        : List<TelemetryPoint>.from(routes[point.droneId] ?? const []);
    route.add(point);
    if (route.length > maxPoints) {
      route.removeRange(0, route.length - maxPoints);
    }
    routes[point.droneId] = route;

    state = TelemetryLiveState(
      latestTelemetryByDrone: latest,
      routePointsByDrone: routes,
    );
    return true;
  }

  void clearDroneRoute(String droneId) {
    final routes = Map<String, List<TelemetryPoint>>.from(
      state.routePointsByDrone,
    )..remove(droneId);
    state = TelemetryLiveState(
      latestTelemetryByDrone: state.latestTelemetryByDrone,
      routePointsByDrone: routes,
    );
  }

  void clearAll() {
    state = TelemetryLiveState.initial();
  }
}

bool _isPlausibleNextPoint(TelemetryPoint? previous, TelemetryPoint next) {
  if (previous == null || previous.missionId != next.missionId) {
    return true;
  }

  final elapsedSec =
      next.timestamp.difference(previous.timestamp).inMilliseconds / 1000;
  if (elapsedSec <= 0) {
    return false;
  }

  // Ignore one-frame coordinate spikes without blocking normal fast movement.
  final distanceM = _distanceMeters(
    previous.lat,
    previous.lon,
    next.lat,
    next.lon,
  );
  final boundedElapsedSec =
      elapsedSec < _minimumJumpWindowSec ? _minimumJumpWindowSec : elapsedSec;
  final allowedM =
      _minimumJumpDistanceM + _maxPlausibleJumpMps * boundedElapsedSec;
  return distanceM <= allowedM;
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
      _cos(lat1) * _cos(lat2) * _sinSquared(deltaLon / 2);
  final c = 2 * _atan2(_sqrt(a), _sqrt(1 - a));
  return earthRadiusM * c;
}

double _degToRad(double value) => value * 3.141592653589793 / 180;

double _sinSquared(double value) {
  final sinValue = _sin(value);
  return sinValue * sinValue;
}

double _sin(double value) => math.sin(value);
double _cos(double value) => math.cos(value);
double _sqrt(double value) => math.sqrt(value);
double _atan2(double y, double x) => math.atan2(y, x);


final selectedDroneIdProvider = StateProvider<String?>((ref) => null);

final selectedTelemetryProvider = Provider<TelemetryPoint?>((ref) {
  final selectedDroneId = ref.watch(selectedDroneIdProvider);
  if (selectedDroneId == null) return null;
  return ref
      .watch(telemetryLiveProvider)
      .latestTelemetryByDrone[selectedDroneId];
});
