import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_view.dart';
import '../../../shared/widgets/section_panel.dart';
import '../../../shared/widgets/severity_badge.dart';
import '../../../shared/widgets/status_chip.dart';
import '../../alerts/domain/alert_models.dart';
import '../../telemetry/application/telemetry_live_provider.dart';
import '../../telemetry/domain/telemetry_point.dart';
import '../application/fleet_provider.dart';
import '../domain/fleet_severity.dart';
import 'fleet_summary_bar.dart';

class FleetScreen extends ConsumerWidget {
  const FleetScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fleet = ref.watch(fleetProvider);

    return Padding(
      padding: const EdgeInsets.all(18),
      child: fleet.when(
        loading: () => const LoadingView(message: 'Loading fleet'),
        error: (error, _) => ErrorView(
          message: error.toString(),
          onRetry: () => ref.read(fleetProvider.notifier).refreshFleet(),
        ),
        data: (state) {
          final drones = state.dronesById.values.toList()
            ..sort((a, b) => a.droneId.compareTo(b.droneId));
          return ListView(
            children: [
              SectionPanel(
                title: 'Fleet Summary',
                icon: Icons.radar,
                child: FleetSummaryBar(summary: state.summary),
              ),
              const SizedBox(height: 14),
              SectionPanel(
                title: 'Drone State',
                icon: Icons.flight_takeoff,
                child: Column(
                  children: [
                    for (final drone in drones)
                      _DroneRow(
                        droneId: drone.droneId,
                        callsign: drone.callsign,
                        typeCode: drone.typeCode,
                        missionId: drone.missionId,
                        batteryPct: drone.batteryPct,
                        signalPct: drone.signalQualityPct,
                        connection: drone.connectionStatus?.apiValue,
                        lastSeenAt: drone.lastSeenAt,
                        severity: effectiveFleetSeverity(drone),
                        onTap: () {
                          ref.read(selectedDroneIdProvider.notifier).state =
                              drone.droneId;
                        },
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

class _DroneRow extends StatelessWidget {
  const _DroneRow({
    required this.droneId,
    required this.callsign,
    required this.typeCode,
    required this.missionId,
    required this.batteryPct,
    required this.signalPct,
    required this.connection,
    required this.lastSeenAt,
    required this.severity,
    required this.onTap,
  });

  final String droneId;
  final String callsign;
  final String typeCode;
  final String? missionId;
  final double? batteryPct;
  final double? signalPct;
  final String? connection;
  final DateTime? lastSeenAt;
  final AlertSeverity? severity;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.border)),
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 14,
          runSpacing: 8,
          children: [
            SizedBox(
              width: 230,
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.navigation, color: AppColors.cyan),
                title: Text(callsign, overflow: TextOverflow.ellipsis),
                subtitle: Text('$droneId / $typeCode'),
              ),
            ),
            StatusChip(
              label: connection ?? 'NO LINK',
              color: connectionColor(connection),
              icon: Icons.sensors,
            ),
            SeverityBadge(severity: severity),
            _Metric(label: 'Mission', value: missionId ?? '-'),
            _Metric(label: 'Battery', value: formatPercent(batteryPct)),
            _Metric(label: 'Signal', value: formatPercent(signalPct)),
            _Metric(label: 'Seen', value: formatDateTime(lastSeenAt)),
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 92,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: AppColors.textMuted)),
          Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
