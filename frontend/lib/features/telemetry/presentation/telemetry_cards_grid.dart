import 'package:flutter/material.dart';

import '../../../core/utils/formatters.dart';
import '../../alerts/domain/alert_models.dart';
import '../../fleet/domain/fleet_models.dart';
import '../domain/telemetry_point.dart';
import 'telemetry_card.dart';

class TelemetryCardsGrid extends StatelessWidget {
  const TelemetryCardsGrid({
    required this.telemetry,
    this.snapshot,
    super.key,
  });

  final TelemetryPoint? telemetry;
  final FleetDroneState? snapshot;

  @override
  Widget build(BuildContext context) {
    final point = telemetry;
    final altitudeM = point?.altitudeM ?? snapshot?.altitudeM;
    final speedMps = point?.speedMps ?? snapshot?.speedMps;
    final batteryPct = point?.batteryPct ?? snapshot?.batteryPct;
    final signalQualityPct =
        point?.signalQualityPct ?? snapshot?.signalQualityPct;
    final headingDeg = point?.headingDeg ?? snapshot?.headingDeg;
    final connectionStatus =
        point?.connectionStatus ?? snapshot?.connectionStatus;
    final activeAlertTypes = snapshot?.activeAlertTypes ?? const <AlertType>[];
    final verticalSpeed = point?.verticalSpeedMps;
    final cards = [
      TelemetryCard(
        title: 'Altitude',
        value: formatAltitude(altitudeM),
        subtitle: verticalSpeed == null
            ? null
            : 'Vertical ${formatSpeed(verticalSpeed)}',
        icon: Icons.height,
      ),
      TelemetryCard(
        title: 'Speed',
        value: formatSpeed(speedMps),
        subtitle: point?.flightMode.apiValue,
        icon: Icons.speed,
      ),
      TelemetryCard(
        title: 'Battery',
        value: formatPercent(batteryPct),
        subtitle: 'Power reserve',
        icon: Icons.battery_5_bar_outlined,
        severity: _batterySeverity(activeAlertTypes),
      ),
      TelemetryCard(
        title: 'Signal',
        value: formatPercent(signalQualityPct),
        subtitle: connectionStatus?.apiValue,
        icon: Icons.network_check,
        severity: _signalSeverity(activeAlertTypes),
      ),
      TelemetryCard(
        title: 'GPS',
        value: point == null ? '-' : '${point.gpsSatellites} sats',
        subtitle: point?.gpsFixType.apiValue,
        icon: Icons.gps_fixed,
        severity: _gpsSeverity(activeAlertTypes),
      ),
      TelemetryCard(
        title: 'Heading',
        value: formatHeading(headingDeg),
        subtitle: 'Aircraft bearing',
        icon: Icons.explore_outlined,
      ),
      TelemetryCard(
        title: 'Temperature',
        value: formatTemperature(point?.temperatureC),
        subtitle: 'System thermal',
        icon: Icons.thermostat,
        severity: _temperatureSeverity(activeAlertTypes),
      ),
      TelemetryCard(
        title: 'Connection',
        value: connectionStatus?.apiValue ?? '-',
        subtitle: point == null ? null : 'Armed: ${point.armed ? 'yes' : 'no'}',
        icon: Icons.sensors,
        severity: _connectionSeverity(activeAlertTypes),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth > 780
            ? 4
            : constraints.maxWidth > 520
                ? 3
                : 2;

        return GridView.count(
          crossAxisCount: columns,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: columns == 2 ? 1.45 : 1.65,
          children: cards,
        );
      },
    );
  }
}

AlertSeverity? _batterySeverity(List<AlertType> activeAlertTypes) {
  if (activeAlertTypes.contains(AlertType.criticalBattery)) {
    return AlertSeverity.critical;
  }
  if (activeAlertTypes.contains(AlertType.lowBattery)) {
    return AlertSeverity.warning;
  }
  return null;
}

AlertSeverity? _signalSeverity(List<AlertType> activeAlertTypes) {
  if (activeAlertTypes.contains(AlertType.lostTelemetry)) {
    return AlertSeverity.critical;
  }
  if (activeAlertTypes.contains(AlertType.lowSignal)) {
    return AlertSeverity.warning;
  }
  return null;
}

AlertSeverity? _gpsSeverity(List<AlertType> activeAlertTypes) {
  return activeAlertTypes.contains(AlertType.gpsWeak)
      ? AlertSeverity.warning
      : null;
}

AlertSeverity? _temperatureSeverity(List<AlertType> activeAlertTypes) {
  return activeAlertTypes.contains(AlertType.highTemperature)
      ? AlertSeverity.warning
      : null;
}

AlertSeverity? _connectionSeverity(List<AlertType> activeAlertTypes) {
  return _signalSeverity(activeAlertTypes);
}
