import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../telemetry/domain/telemetry_point.dart';

class TelemetryLineChart extends StatelessWidget {
  const TelemetryLineChart({
    required this.title,
    required this.points,
    required this.valueOf,
    required this.color,
    super.key,
  });

  final String title;
  final List<TelemetryPoint> points;
  final double Function(TelemetryPoint point) valueOf;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final spots = _spots();

    return SizedBox(
      height: 220,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: spots.length < 2
                    ? const Center(
                        child: Text(
                          'Not enough telemetry',
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                      )
                    : LineChart(
                        LineChartData(
                          gridData: const FlGridData(show: true),
                          titlesData: FlTitlesData(
                            leftTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 48,
                                getTitlesWidget: _axisTitle,
                              ),
                            ),
                            rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                          ),
                          borderData: FlBorderData(
                            border: Border.all(color: AppColors.border),
                          ),
                          lineBarsData: [
                            LineChartBarData(
                              spots: spots,
                              color: color,
                              barWidth: 3,
                              dotData: const FlDotData(show: false),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<FlSpot> _spots() {
    if (points.isEmpty) return const [];
    final start = points.first.timestamp;
    return points.map((point) {
      final x = point.timestamp.difference(start).inSeconds.toDouble();
      return FlSpot(x, valueOf(point));
    }).toList();
  }
}

Widget _axisTitle(double value, TitleMeta meta) {
  return SideTitleWidget(
    axisSide: meta.axisSide,
    space: 6,
    child: SizedBox(
      width: 42,
      child: Text(
        _formatAxisValue(value),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.visible,
        textAlign: TextAlign.right,
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 12,
          height: 1,
        ),
      ),
    ),
  );
}

String _formatAxisValue(double value) {
  final normalized = value.abs() < 0.000001 ? 0.0 : value;
  if ((normalized - normalized.roundToDouble()).abs() < 0.000001) {
    return normalized.round().toString();
  }

  final decimals = normalized.abs() < 1 ? 2 : 1;
  return normalized.toStringAsFixed(decimals);
}
