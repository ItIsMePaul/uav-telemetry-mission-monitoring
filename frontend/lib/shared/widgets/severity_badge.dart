import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../features/alerts/domain/alert_models.dart';

class SeverityBadge extends StatelessWidget {
  const SeverityBadge({required this.severity, super.key});

  final AlertSeverity? severity;

  @override
  Widget build(BuildContext context) {
    final value = severity;
    final color = switch (value) {
      AlertSeverity.critical => AppColors.red,
      AlertSeverity.warning => AppColors.amber,
      AlertSeverity.info => AppColors.cyan,
      null => AppColors.textMuted,
    };
    final label = value == null ? 'NORMAL' : value.apiValue;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
