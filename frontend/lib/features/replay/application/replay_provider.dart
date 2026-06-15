import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/replay_state.dart';
import '../../telemetry/domain/telemetry_point.dart';

final replayProvider =
    NotifierProvider<ReplayNotifier, ReplayState>(ReplayNotifier.new);

class ReplayNotifier extends Notifier<ReplayState> {
  Timer? _timer;

  @override
  ReplayState build() {
    ref.onDispose(() {
      _timer?.cancel();
    });
    return ReplayState.initial();
  }

  void load(List<TelemetryPoint> points, String missionId) {
    _timer?.cancel();
    state = ReplayState(
      missionId: missionId,
      points: points,
      currentIndex: 0,
      isPlaying: false,
      playbackSpeed: 1,
    );
  }

  void replacePoints(List<TelemetryPoint> points, String missionId) {
    if (state.missionId != missionId) {
      load(points, missionId);
      return;
    }

    if (_samePointTail(state.points, points)) {
      return;
    }

    final wasAtTail =
        state.points.isEmpty || state.currentIndex >= state.points.length - 1;
    final currentIndex = points.isEmpty
        ? 0
        : wasAtTail
            ? points.length - 1
            : _clampIndex(state.currentIndex, points.length - 1);

    state = state.copyWith(
      points: points,
      currentIndex: currentIndex,
    );
  }

  void play() {
    if (state.points.isEmpty) return;
    state = state.copyWith(isPlaying: true);
    _timer?.cancel();
    _timer = Timer.periodic(
      Duration(milliseconds: (1000 / state.playbackSpeed).round()),
      (_) {
        final next = state.currentIndex + 1;
        if (next >= state.points.length) {
          pause();
          return;
        }
        state = state.copyWith(currentIndex: next);
      },
    );
  }

  void pause() {
    _timer?.cancel();
    state = state.copyWith(isPlaying: false);
  }

  void setIndex(int index) {
    if (index < 0 || index >= state.points.length) return;
    state = state.copyWith(currentIndex: index);
  }

  void setSpeed(double speed) {
    state = state.copyWith(playbackSpeed: speed);
    if (state.isPlaying) play();
  }
}

bool _samePointTail(List<TelemetryPoint> left, List<TelemetryPoint> right) {
  if (left.length != right.length) {
    return false;
  }
  if (left.isEmpty) {
    return true;
  }

  return left.last.timestamp == right.last.timestamp &&
      left.last.missionId == right.last.missionId &&
      left.last.droneId == right.last.droneId;
}

int _clampIndex(int index, int maxIndex) {
  if (index < 0) {
    return 0;
  }
  if (index > maxIndex) {
    return maxIndex;
  }
  return index;
}
