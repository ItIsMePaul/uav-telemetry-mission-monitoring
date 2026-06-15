import '../../telemetry/domain/telemetry_point.dart';

class ReplayState {
  const ReplayState({
    required this.missionId,
    required this.points,
    required this.currentIndex,
    required this.isPlaying,
    required this.playbackSpeed,
  });

  final String? missionId;
  final List<TelemetryPoint> points;
  final int currentIndex;
  final bool isPlaying;
  final double playbackSpeed;

  TelemetryPoint? get currentPoint {
    if (points.isEmpty || currentIndex < 0 || currentIndex >= points.length) {
      return null;
    }
    return points[currentIndex];
  }

  factory ReplayState.initial() {
    return const ReplayState(
      missionId: null,
      points: [],
      currentIndex: 0,
      isPlaying: false,
      playbackSpeed: 1,
    );
  }

  ReplayState copyWith({
    String? missionId,
    List<TelemetryPoint>? points,
    int? currentIndex,
    bool? isPlaying,
    double? playbackSpeed,
  }) {
    return ReplayState(
      missionId: missionId ?? this.missionId,
      points: points ?? this.points,
      currentIndex: currentIndex ?? this.currentIndex,
      isPlaying: isPlaying ?? this.isPlaying,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
    );
  }
}
