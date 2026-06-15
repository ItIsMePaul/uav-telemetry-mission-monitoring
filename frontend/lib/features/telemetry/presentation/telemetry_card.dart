import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../alerts/domain/alert_models.dart';

class TelemetryCard extends StatelessWidget {
  const TelemetryCard({
    required this.title,
    required this.value,
    required this.icon,
    this.subtitle,
    this.severity,
    super.key,
  });

  final String title;
  final String value;
  final String? subtitle;
  final IconData icon;
  final AlertSeverity? severity;

  @override
  Widget build(BuildContext context) {
    final color = switch (severity) {
      AlertSeverity.critical => AppColors.red,
      AlertSeverity.warning => AppColors.amber,
      AlertSeverity.info => AppColors.cyan,
      null => AppColors.cyan,
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.textMuted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.textMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
