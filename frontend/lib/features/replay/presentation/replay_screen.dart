import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_cancellable_tile_provider/flutter_map_cancellable_tile_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_view.dart';
import '../../../shared/widgets/section_panel.dart';
import '../../missions/application/missions_provider.dart';
import '../application/replay_provider.dart';
import '../domain/replay_state.dart';

class ReplayScreen extends ConsumerWidget {
  const ReplayScreen({required this.missionId, super.key});

  final String missionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final details = ref.watch(missionDetailsProvider(missionId));

    return Padding(
      padding: const EdgeInsets.all(18),
      child: details.when(
        loading: () => const LoadingView(message: 'Loading replay'),
        error: (error, _) => ErrorView(message: error.toString()),
        data: (detailsState) {
          final replay = ref.watch(replayProvider);
          if (replay.missionId != missionId &&
              detailsState.telemetryPoints.isNotEmpty) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              ref
                  .read(replayProvider.notifier)
                  .load(detailsState.telemetryPoints, missionId);
            });
          }

          final current = replay.currentPoint;

          return ListView(
            children: [
              SectionPanel(
                title: 'Replay $missionId',
                icon: Icons.play_circle_outline,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 460,
                      child: _ReplayMap(replay: replay),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        IconButton.filled(
                          tooltip: replay.isPlaying ? 'Pause' : 'Play',
                          onPressed: replay.isPlaying
                              ? ref.read(replayProvider.notifier).pause
                              : ref.read(replayProvider.notifier).play,
                          icon: Icon(
                            replay.isPlaying ? Icons.pause : Icons.play_arrow,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Slider(
                            min: 0,
                            max: replay.points.isEmpty
                                ? 0
                                : (replay.points.length - 1).toDouble(),
                            value: replay.points.isEmpty
                                ? 0
                                : replay.currentIndex.toDouble(),
                            onChanged: replay.points.isEmpty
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
                          selected: {replay.playbackSpeed},
                          onSelectionChanged: (value) {
                            ref
                                .read(replayProvider.notifier)
                                .setSpeed(value.first);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 14,
                      runSpacing: 8,
                      children: [
                        _ReplayMetric(
                          'Frame',
                          '${replay.currentIndex + 1}/${replay.points.length}',
                        ),
                        _ReplayMetric(
                            'Time', formatDateTime(current?.timestamp)),
                        _ReplayMetric(
                            'Alt', formatAltitude(current?.altitudeM)),
                        _ReplayMetric('Speed', formatSpeed(current?.speedMps)),
                        _ReplayMetric(
                            'Battery', formatPercent(current?.batteryPct)),
                        _ReplayMetric(
                            'Signal', formatPercent(current?.signalQualityPct)),
                      ],
                    ),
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

class _ReplayMap extends StatelessWidget {
  const _ReplayMap({required this.replay});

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

class _ReplayMetric extends StatelessWidget {
  const _ReplayMetric(this.label, this.value);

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
