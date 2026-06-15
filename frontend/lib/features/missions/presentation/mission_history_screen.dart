import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_view.dart';
import '../../../shared/widgets/section_panel.dart';
import '../application/missions_provider.dart';
import '../domain/mission_models.dart';

class MissionHistoryScreen extends ConsumerWidget {
  const MissionHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final missions = ref.watch(missionsProvider);

    return Padding(
      padding: const EdgeInsets.all(18),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SizedBox(
            height: constraints.maxHeight,
            child: SectionPanel(
              title: 'Mission History',
              icon: Icons.route_outlined,
              expandChild: true,
              trailing: IconButton(
                tooltip: 'Refresh missions',
                onPressed: () =>
                    ref.read(missionsProvider.notifier).refreshMissions(),
                icon: const Icon(Icons.refresh),
              ),
              child: missions.when(
                loading: () => const LoadingView(),
                error: (error, _) => ErrorView(
                  message: error.toString(),
                  onRetry: () =>
                      ref.read(missionsProvider.notifier).refreshMissions(),
                ),
                data: (items) {
                  final fleetRunCounts = _fleetRunCounts(items);
                  return ListView(
                    children: [
                      for (final mission in items)
                        _MissionRow(
                          mission: mission,
                          fleetRunCount:
                              fleetRunCounts[mission.fleetMissionId],
                          onOpen: () => context.go('/missions/${mission.id}'),
                        ),
                    ],
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MissionRow extends StatelessWidget {
  const _MissionRow({
    required this.mission,
    required this.fleetRunCount,
    required this.onOpen,
  });

  final MissionSummary mission;
  final int? fleetRunCount;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: 980,
          child: Row(
            children: [
              Expanded(
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(mission.name),
                  subtitle: Text(
                    '${mission.id} / ${mission.droneId} / ${mission.scenarioName ?? '-'}',
                  ),
                ),
              ),
              _MissionMetric('Status', mission.status.apiValue),
              _MissionMetric('Fleet run', _fleetRunLabel(mission, fleetRunCount)),
              _MissionMetric('Started', formatDateTime(mission.startTime)),
              _MissionMetric('Alerts', '${mission.alertCount}'),
              PopupMenuButton<_MissionAction>(
                tooltip: 'Mission actions',
                icon: const Icon(Icons.more_horiz),
                onSelected: (action) {
                  if (action == _MissionAction.stats) {
                    onOpen();
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: _MissionAction.stats,
                    child: _MissionActionItem(
                      icon: Icons.query_stats,
                      label: 'Stats',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _MissionAction { stats }

Map<String?, int> _fleetRunCounts(List<MissionSummary> missions) {
  final counts = <String?, int>{};
  for (final mission in missions) {
    final fleetMissionId = mission.fleetMissionId;
    if (fleetMissionId == null || fleetMissionId.isEmpty) {
      continue;
    }
    counts[fleetMissionId] = (counts[fleetMissionId] ?? 0) + 1;
  }
  return counts;
}

String _fleetRunLabel(MissionSummary mission, int? count) {
  final fleetMissionId = mission.fleetMissionId;
  if (fleetMissionId == null || fleetMissionId.isEmpty) {
    return '-';
  }

  final suffix = count == null ? '' : ' ($count drones)';
  return '$fleetMissionId$suffix';
}

class _MissionActionItem extends StatelessWidget {
  const _MissionActionItem({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.cyan, size: 20),
        const SizedBox(width: 10),
        Text(label),
      ],
    );
  }
}

class _MissionMetric extends StatelessWidget {
  const _MissionMetric(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 96,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: AppColors.textMuted)),
          Text(value, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
