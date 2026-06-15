import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_cancellable_tile_provider/flutter_map_cancellable_tile_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../app/theme/app_colors.dart';
import '../../alerts/domain/alert_models.dart';
import '../../telemetry/application/telemetry_live_provider.dart';
import '../../telemetry/domain/telemetry_point.dart';
import '../domain/fleet_models.dart';
import '../domain/fleet_severity.dart';

final showOfflineDronesOnMapProvider = StateProvider<bool>((ref) => false);

class LiveFleetMap extends ConsumerWidget {
  const LiveFleetMap({required this.drones, super.key});

  final Map<String, FleetDroneState> drones;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedDroneId = ref.watch(selectedDroneIdProvider);
    final routes = ref.watch(telemetryLiveProvider).routePointsByDrone;
    final showOffline = ref.watch(showOfflineDronesOnMapProvider);
    final positionedDrones = drones.values
        .where((drone) => drone.lat != null && drone.lon != null)
        .where((drone) => showOffline || !_isOffline(drone))
        .toList();
    final visibleDroneIds = positionedDrones
        .map((drone) => drone.droneId)
        .toSet();
    final offlineDroneIds = positionedDrones
        .where(_isOffline)
        .map((drone) => drone.droneId)
        .toSet();

    final center = positionedDrones.isEmpty
        ? const LatLng(49.8397, 24.0297)
        : LatLng(positionedDrones.first.lat!, positionedDrones.first.lon!);

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Stack(
        children: [
          FlutterMap(
            options: MapOptions(initialCenter: center, initialZoom: 13),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.uav_telemetry_frontend',
                tileProvider: CancellableNetworkTileProvider(),
              ),
              PolylineLayer(
                polylines: _buildPolylines(
                  routes,
                  visibleDroneIds: visibleDroneIds,
                  offlineDroneIds: offlineDroneIds,
                  selectedDroneId: selectedDroneId,
                ),
              ),
              MarkerLayer(
                markers: [
                  for (final drone in positionedDrones)
                    Marker(
                      point: LatLng(drone.lat!, drone.lon!),
                      width: 94,
                      height: 86,
                      child: _DroneMarker(
                        drone: drone,
                        offline: _isOffline(drone),
                        selected: drone.droneId == selectedDroneId,
                        onTap: () {
                          ref.read(selectedDroneIdProvider.notifier).state =
                              drone.droneId;
                        },
                      ),
                    ),
                ],
              ),
            ],
          ),
          if (positionedDrones.isEmpty)
            const Positioned(
              left: 14,
              top: 14,
              child: _NoLiveDronesBadge(),
            ),
        ],
      ),
    );
  }

  List<Polyline> _buildPolylines(
    Map<String, List<TelemetryPoint>> routes, {
    required Set<String> visibleDroneIds,
    required Set<String> offlineDroneIds,
    required String? selectedDroneId,
  }) {
    final entries =
        routes.entries
            .where(
              (entry) =>
                  entry.value.length > 1 && visibleDroneIds.contains(entry.key),
            )
            .toList()
          ..sort((left, right) {
            if (left.key == selectedDroneId) return 1;
            if (right.key == selectedDroneId) return -1;
            return left.key.compareTo(right.key);
          });

    return entries.map((entry) {
      final selected = entry.key == selectedDroneId;
      final offline = offlineDroneIds.contains(entry.key);
      final color = droneMapColor(entry.key);
      return Polyline(
        points: [
          for (final point in entry.value) LatLng(point.lat, point.lon),
        ],
        strokeWidth: selected ? 7 : 3.5,
        color: color.withValues(
          alpha: offline ? 0.18 : selected ? 1 : 0.48,
        ),
      );
    }).toList();
  }
}

bool _isOffline(FleetDroneState drone) {
  return drone.connectionStatus == ConnectionStatus.lost;
}

class _NoLiveDronesBadge extends StatelessWidget {
  const _NoLiveDronesBadge();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.sensors_off, color: AppColors.textMuted, size: 16),
            SizedBox(width: 7),
            Text(
              'No live drones',
              style: TextStyle(color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _DroneMarker extends StatefulWidget {
  const _DroneMarker({
    required this.drone,
    required this.offline,
    required this.selected,
    required this.onTap,
  });

  final FleetDroneState drone;
  final bool offline;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_DroneMarker> createState() => _DroneMarkerState();
}

class _DroneMarkerState extends State<_DroneMarker>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _pulse;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    )..repeat(reverse: true);
    _pulse = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final drone = widget.drone;
    final severity = effectiveFleetSeverity(drone);
    final droneColor = droneMapColor(drone.droneId);
    final alertColor = switch (severity) {
      AlertSeverity.critical => AppColors.red,
      AlertSeverity.warning => AppColors.amber,
      AlertSeverity.info => AppColors.cyan,
      null => null,
    };
    final ringColor =
        alertColor ?? (widget.selected ? Colors.white : droneColor);
    final markerOpacity = widget.offline ? 0.38 : 1.0;

    return GestureDetector(
      onTap: widget.onTap,
      child: Opacity(
        opacity: markerOpacity,
        child: SizedBox(
          width: 86,
          height: 76,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              AnimatedBuilder(
                animation: _pulse,
                builder: (context, child) {
                  final glow = widget.offline
                      ? 0.08
                      : widget.selected
                          ? 0.58
                          : 0.28 + _pulse.value * 0.22;
                  return Container(
                    width: widget.selected ? 56 : 44,
                    height: widget.selected ? 56 : 44,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: ringColor,
                        width: widget.selected ? 4 : 2.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: ringColor.withValues(alpha: glow),
                          blurRadius: widget.selected ? 20 : 12,
                          spreadRadius: widget.selected ? 3 : 1,
                        ),
                      ],
                    ),
                    child: child,
                  );
                },
                child: Transform.rotate(
                  angle: (drone.headingDeg ?? 0) * math.pi / 180,
                  child: Icon(
                    drone.typeCode.contains('FIXED_WING')
                        ? Icons.flight
                        : Icons.navigation,
                    color: droneColor,
                    size: widget.selected ? 31 : 25,
                  ),
                ),
              ),
              if (!widget.offline &&
                  (severity == AlertSeverity.warning ||
                      severity == AlertSeverity.critical))
                Positioned(
                  top: 0,
                  right: 5,
                  child: _BlinkingAlertLetter(
                    severity: severity!,
                    pulse: _pulse,
                  ),
                ),
              Positioned(
                bottom: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.surface.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: ringColor.withValues(alpha: 0.8)),
                  ),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Text(
                      drone.droneId,
                      style: TextStyle(
                        color: widget.selected ? Colors.white : droneColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BlinkingAlertLetter extends StatelessWidget {
  const _BlinkingAlertLetter({
    required this.severity,
    required this.pulse,
  });

  final AlertSeverity severity;
  final Animation<double> pulse;

  @override
  Widget build(BuildContext context) {
    final critical = severity == AlertSeverity.critical;
    return AnimatedBuilder(
      animation: pulse,
      builder: (context, child) {
        return Opacity(
          opacity: 0.45 + pulse.value * 0.55,
          child: child,
        );
      },
      child: Container(
        width: 24,
        height: 24,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: critical ? AppColors.red : AppColors.amber,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: (critical ? AppColors.red : AppColors.amber)
                  .withValues(alpha: 0.6),
              blurRadius: 10,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Text(
          critical ? 'C' : 'W',
          style: const TextStyle(
            color: Colors.black,
            fontSize: 13,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}

Color droneMapColor(String droneId) {
  const palette = [
    Color(0xFFFF2D55),
    Color(0xFFFF9500),
    Color(0xFFFFFF00),
    Color(0xFF00E676),
    Color(0xFF00D5FF),
    Color(0xFF2979FF),
    Color(0xFFD500F9),
    Color(0xFFFF00A8),
  ];

  var hash = 0;
  for (final unit in droneId.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return palette[hash % palette.length];
}
