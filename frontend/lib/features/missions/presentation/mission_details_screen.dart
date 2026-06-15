import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_cancellable_tile_provider/flutter_map_cancellable_tile_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_view.dart';
import '../../../shared/widgets/section_panel.dart';
import '../../alerts/presentation/alert_tile.dart';
import '../../charts/presentation/telemetry_line_chart.dart';
import '../../replay/application/replay_provider.dart';
import '../../replay/domain/replay_state.dart';
import '../../telemetry/domain/telemetry_point.dart';
import '../application/missions_provider.dart';
import '../domain/mission_models.dart';

class MissionDetailsScreen extends ConsumerStatefulWidget {
  const MissionDetailsScreen({required this.missionId, super.key});

  final String missionId;

  @override
  ConsumerState<MissionDetailsScreen> createState() =>
      _MissionDetailsScreenState();
}

class _MissionDetailsScreenState extends ConsumerState<MissionDetailsScreen> {
  late final ActiveMissionDetailsTracker _activeMissionTracker;

  @override
  void initState() {
    super.initState();
    _activeMissionTracker = ref.read(activeMissionDetailsTrackerProvider);
    _activeMissionTracker.missionId = widget.missionId;
  }

  @override
  void didUpdateWidget(MissionDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.missionId == widget.missionId) {
      return;
    }

    _activeMissionTracker.missionId = widget.missionId;
  }

  @override
  void dispose() {
    if (_activeMissionTracker.missionId == widget.missionId) {
      _activeMissionTracker.missionId = null;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final details = ref.watch(missionDetailsProvider(widget.missionId));

    return Padding(
      padding: const EdgeInsets.all(18),
      child: details.when(
        loading: () => const LoadingView(message: 'Loading mission details'),
        error: (error, _) => ErrorView(message: error.toString()),
        data: (state) {
          final stats = state.stats;
          return ListView(
            children: [
              SectionPanel(
                title: 'Mission ${state.mission.id}',
                icon: Icons.route,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => context.go('/missions'),
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('Back'),
                    ),
                  ],
                ),
                child: Wrap(
                  spacing: 14,
                  runSpacing: 10,
                  children: [
                    _Stat('Drone', state.mission.droneId),
                    _Stat('Fleet run', state.mission.fleetMissionId ?? '-'),
                    _Stat('Status', state.mission.status.apiValue),
                    _Stat('Duration', formatDuration(stats.durationSec)),
                    _Stat('Avg speed', formatSpeed(stats.avgSpeedMps)),
                    _Stat('Max speed', formatSpeed(stats.maxSpeedMps)),
                    _Stat('Max alt', formatAltitude(stats.maxAltitudeM)),
                    _Stat('Min battery', formatPercent(stats.minBatteryPct)),
                    _Stat('Alerts', '${state.alerts.length}'),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SectionPanel(
                title: 'Mission Player',
                icon: Icons.play_circle_outline,
                child: _MissionPlayer(
                  missionId: state.mission.id,
                  points: state.telemetryPoints,
                ),
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth > 900 ? 2 : 1;
                  return GridView.count(
                    crossAxisCount: columns,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: columns == 2 ? 2.1 : 1.75,
                    children: [
                      TelemetryLineChart(
                        title: 'Altitude',
                        points: state.telemetryPoints,
                        valueOf: (point) => point.altitudeM,
                        color: AppColors.cyan,
                      ),
                      TelemetryLineChart(
                        title: 'Speed',
                        points: state.telemetryPoints,
                        valueOf: (point) => point.speedMps,
                        color: AppColors.green,
                      ),
                      TelemetryLineChart(
                        title: 'Battery',
                        points: state.telemetryPoints,
                        valueOf: (point) => point.batteryPct,
                        color: AppColors.amber,
                      ),
                      TelemetryLineChart(
                        title: 'Signal',
                        points: state.telemetryPoints,
                        valueOf: (point) => point.signalQualityPct,
                        color: AppColors.violet,
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 14),
              SectionPanel(
                title: 'Mission Alerts',
                icon: Icons.warning_amber_outlined,
                child: Column(
                  children: [
                    for (final alert in state.alerts) AlertTile(alert: alert),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MissionPlayer extends ConsumerWidget {
  const _MissionPlayer({
    required this.missionId,
    required this.points,
  });

  final String missionId;
  final List<TelemetryPoint> points;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final replay = ref.watch(replayProvider);
    if (points.isNotEmpty && _replayNeedsPointSync(replay, missionId, points)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(replayProvider.notifier).replacePoints(points, missionId);
      });
    }

    final visibleReplay =
        replay.missionId == missionId ? replay : ReplayState.initial();
    final current = visibleReplay.currentPoint;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 420,
          child: _MissionPlayerMap(replay: visibleReplay),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            IconButton.filled(
              tooltip: visibleReplay.isPlaying ? 'Pause' : 'Play',
              onPressed: visibleReplay.points.isEmpty
                  ? null
                  : visibleReplay.isPlaying
                      ? ref.read(replayProvider.notifier).pause
                      : ref.read(replayProvider.notifier).play,
              icon: Icon(
                visibleReplay.isPlaying ? Icons.pause : Icons.play_arrow,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Slider(
                min: 0,
                max: visibleReplay.points.isEmpty
                    ? 0
                    : (visibleReplay.points.length - 1).toDouble(),
                value: visibleReplay.points.isEmpty
                    ? 0
                    : visibleReplay.currentIndex.toDouble(),
                onChanged: visibleReplay.points.isEmpty
                    ? null
                    : (value) {
                        ref
                            .read(replayProvider.notifier)
                            .setIndex(value.round());
                      },
              ),
            ),
            const SizedBox(width: 10),
            SegmentedButton<double>(
              segments: const [
                ButtonSegment(value: 1, label: Text('1x')),
                ButtonSegment(value: 2, label: Text('2x')),
                ButtonSegment(value: 4, label: Text('4x')),
              ],
              selected: {visibleReplay.playbackSpeed},
              onSelectionChanged: visibleReplay.points.isEmpty
                  ? null
                  : (value) {
                      ref.read(replayProvider.notifier).setSpeed(value.first);
                    },
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 8,
          children: [
            _PlayerMetric(
              'Frame',
              visibleReplay.points.isEmpty
                  ? '-'
                  : '${visibleReplay.currentIndex + 1}/${visibleReplay.points.length}',
            ),
            _PlayerMetric('Time', formatDateTime(current?.timestamp)),
            _PlayerMetric('Alt', formatAltitude(current?.altitudeM)),
            _PlayerMetric('Speed', formatSpeed(current?.speedMps)),
            _PlayerMetric('Battery', formatPercent(current?.batteryPct)),
            _PlayerMetric('Signal', formatPercent(current?.signalQualityPct)),
          ],
        ),
      ],
    );
  }
}

bool _replayNeedsPointSync(
  ReplayState replay,
  String missionId,
  List<TelemetryPoint> points,
) {
  if (replay.missionId != missionId) {
    return true;
  }
  if (replay.points.length != points.length) {
    return true;
  }
  if (points.isEmpty) {
    return false;
  }

  return replay.points.last.timestamp != points.last.timestamp;
}

class _MissionPlayerMap extends StatelessWidget {
  const _MissionPlayerMap({required this.replay});

  final ReplayState replay;

  @override
  Widget build(BuildContext context) {
    final points = replay.points;
    final current = replay.currentPoint;
    final center = current == null
        ? const LatLng(49.8397, 24.0297)
        : LatLng(current.lat, current.lon);

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: FlutterMap(
        options: MapOptions(initialCenter: center, initialZoom: 14),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.uav_telemetry_frontend',
            tileProvider: CancellableNetworkTileProvider(),
          ),
          if (points.length > 1)
            PolylineLayer(
              polylines: [
                Polyline(
                  points: [
                    for (final point in points) LatLng(point.lat, point.lon),
                  ],
                  color: AppColors.cyan.withValues(alpha: 0.78),
                  strokeWidth: 3,
                ),
              ],
            ),
          if (current != null)
            MarkerLayer(
              markers: [
                Marker(
                  point: LatLng(current.lat, current.lon),
                  width: 54,
                  height: 54,
                  child: Transform.rotate(
                    angle: current.headingDeg * math.pi / 180,
                    child: const Icon(
                      Icons.navigation,
                      color: AppColors.amber,
                      size: 38,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _PlayerMetric extends StatelessWidget {
  const _PlayerMetric(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 110,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: AppColors.textMuted)),
          Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 140,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: AppColors.textMuted)),
              const SizedBox(height: 5),
              Text(
                value,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
