import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/widgets/empty_view.dart';
import '../../fleet/application/fleet_provider.dart';
import '../../fleet/domain/fleet_models.dart';
import '../application/alerts_provider.dart';
import '../domain/display_alert.dart';
import 'alert_tile.dart';

class ActiveAlertsPanel extends ConsumerWidget {
  const ActiveAlertsPanel({this.maxItems = 5, super.key});

  final int maxItems;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(alertsProvider);
    final fleet = ref.watch(fleetProvider).valueOrNull;
    final alerts = buildDisplayAlerts(
      state.activeAlerts,
      fleet?.dronesById.values ?? const <FleetDroneState>[],
    )
        .take(maxItems)
        .toList();

    if (alerts.isEmpty) {
      return const SizedBox(
        height: 160,
        child: EmptyView(
          message: 'No active alerts',
          icon: Icons.verified_outlined,
        ),
      );
    }

    return Column(
      children: [
        for (final item in alerts)
          AlertTile(
            alert: item.alert,
            onResolve: item.canResolve
                ? () {
                    ref
                        .read(alertsProvider.notifier)
                        .resolveAlert(item.alert.id);
                  }
                : null,
          ),
      ],
    );
  }
}
