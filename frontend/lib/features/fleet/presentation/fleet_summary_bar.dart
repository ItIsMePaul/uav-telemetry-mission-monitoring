import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../domain/fleet_models.dart';

class FleetSummaryBar extends StatelessWidget {
  const FleetSummaryBar({required this.summary, super.key});

  final FleetSummary? summary;

  @override
  Widget build(BuildContext context) {
    final items = [
      _SummaryItem('Total', '${summary?.totalDrones ?? 0}', Icons.flight),
      _SummaryItem('Active', '${summary?.activeDrones ?? 0}', Icons.radar),
      _SummaryItem('Offline', '${summary?.offlineDrones ?? 0}', Icons.cloud_off),
      _SummaryItem('Missions', '${summary?.activeMissions ?? 0}', Icons.route),
      _SummaryItem('Warnings', '${summary?.warningAlerts ?? 0}', Icons.warning),
      _SummaryItem('Critical', '${summary?.criticalAlerts ?? 0}', Icons.error),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth > 1000
            ? 6
            : constraints.maxWidth > 700
                ? 4
                : 2;

        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: columns,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: columns == 6
              ? 4.4
              : columns == 4
                  ? 3.8
                  : 3.2,
          children: items.map((item) => _SummaryTile(item)).toList(),
        );
      },
    );
  }
}

class _SummaryItem {
  const _SummaryItem(this.label, this.value, this.icon);

  final String label;
  final String value;
  final IconData icon;
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile(this.item);

  final _SummaryItem item;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            Icon(item.icon, color: AppColors.cyan, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          height: 1.05,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
