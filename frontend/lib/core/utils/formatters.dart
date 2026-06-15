import 'package:intl/intl.dart';

String formatAltitude(double? value) {
  return value == null ? '-' : '${value.toStringAsFixed(1)} m';
}

String formatSpeed(double? value) {
  return value == null ? '-' : '${value.toStringAsFixed(1)} m/s';
}

String formatPercent(double? value) {
  return value == null ? '-' : '${value.toStringAsFixed(0)}%';
}

String formatHeading(double? value) {
  return value == null ? '-' : '${value.toStringAsFixed(0)} deg';
}

String formatTemperature(double? value) {
  return value == null ? '-' : '${value.toStringAsFixed(1)} C';
}

String formatDateTime(DateTime? value) {
  if (value == null) return '-';
  return DateFormat('HH:mm:ss').format(value.toLocal());
}

String formatDuration(int seconds) {
  final minutes = seconds ~/ 60;
  final remainder = seconds % 60;
  return '${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}';
}
