import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/severity_badge.dart';
import '../domain/alert_models.dart';

class AlertTile extends StatelessWidget {
  const AlertTile({
    required this.alert,
    this.onResolve,
    super.key,
  });

  final AlertModel alert;
  final VoidCallback? onResolve;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            alert.severity == AlertSeverity.critical
                ? Icons.error_outline
                : Icons.warning_amber_outlined,
            color: alert.severity == AlertSeverity.critical
                ? AppColors.red
                : AppColors.amber,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      alert.type.apiValue,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    SeverityBadge(severity: alert.severity),
                  ],
                ),
                const SizedBox(height: 4),
                Text(alert.message),
                const SizedBox(height: 4),
                Text(
                  '${alert.droneId} / ${alert.missionId} / ${formatDateTime(alert.timestamp)}',
                  style: const TextStyle(color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          if (onResolve != null)
            IconButton(
              tooltip: 'Resolve alert',
              onPressed: onResolve,
              icon: const Icon(Icons.done),
            ),
        ],
      ),
    );
  }
}
