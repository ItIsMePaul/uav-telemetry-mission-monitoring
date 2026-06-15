import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uav_telemetry_frontend/features/telemetry/domain/telemetry_point.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/severity_badge.dart';
import '../../../shared/widgets/status_chip.dart';
import '../../telemetry/application/telemetry_live_provider.dart';
import '../../telemetry/presentation/telemetry_cards_grid.dart';
import '../domain/fleet_models.dart';
import '../domain/fleet_severity.dart';

class SelectedDronePanel extends ConsumerWidget {
  const SelectedDronePanel({required this.drones, super.key});

  final Map<String, FleetDroneState> drones;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedDroneId = ref.watch(selectedDroneIdProvider);
    final selected = selectedDroneId == null ? null : drones[selectedDroneId];
    final telemetry = ref.watch(selectedTelemetryProvider);

    if (selected == null) {
      return const Center(
        child: Text(
          'Select a drone marker or fleet row',
          style: TextStyle(color: AppColors.textMuted),
        ),
      );
    }

    final severity = effectiveFleetSeverity(selected);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      selected.callsign,
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${selected.droneId} / ${selected.typeCode}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              SeverityBadge(severity: severity),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              StatusChip(
                label: selected.connectionStatus?.apiValue ?? 'NO LINK',
                color: connectionColor(selected.connectionStatus?.apiValue),
                icon: Icons.sensors,
              ),
              StatusChip(
                label: 'Mission ${selected.missionId ?? '-'}',
                color: AppColors.violet,
                icon: Icons.route,
              ),
              StatusChip(
                label: 'Seen ${formatDateTime(selected.lastSeenAt)}',
                color: AppColors.textMuted,
                icon: Icons.schedule,
              ),
            ],
          ),
          const SizedBox(height: 14),
          TelemetryCardsGrid(telemetry: telemetry, snapshot: selected),
        ],
      ),
    );
  }
}
