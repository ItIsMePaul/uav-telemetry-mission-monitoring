import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/widgets/empty_view.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_view.dart';
import '../../../shared/widgets/section_panel.dart';
import '../../fleet/application/fleet_provider.dart';
import '../../fleet/domain/fleet_models.dart';
import '../application/alerts_provider.dart';
import '../domain/alert_models.dart';
import '../domain/display_alert.dart';
import 'alert_tile.dart';

class AlertsScreen extends ConsumerStatefulWidget {
  const AlertsScreen({super.key});

  @override
  ConsumerState<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends ConsumerState<AlertsScreen> {
  AlertSeverity? _filter;

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(alertsProvider.notifier).refreshActiveAlerts(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(alertsProvider);
    final fleet = ref.watch(fleetProvider).valueOrNull;
    final displayAlerts = buildDisplayAlerts(
      state.activeAlerts,
      fleet?.dronesById.values ?? const <FleetDroneState>[],
    );
    final alerts = displayAlerts
        .where((item) => _filter == null || item.alert.severity == _filter)
        .toList();

    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        SectionPanel(
          title: 'Alerts',
          icon: Icons.warning_amber_outlined,
          child: state.isLoading
              ? const SizedBox(height: 260, child: LoadingView())
              : state.error != null
                  ? ErrorView(
                      message: state.error!,
                      onRetry: () {
                        ref.read(alertsProvider.notifier).refreshActiveAlerts();
                      },
                    )
                  : SizedBox(
                      width: double.infinity,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilterChip(
                                label: const Text('All'),
                                selected: _filter == null,
                                onSelected: (_) {
                                  setState(() => _filter = null);
                                },
                              ),
                              for (final severity in AlertSeverity.values)
                                FilterChip(
                                  label: Text(severity.apiValue),
                                  selected: _filter == severity,
                                  onSelected: (_) {
                                    setState(() => _filter = severity);
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (alerts.isEmpty)
                            SizedBox(
                              height: 260,
                              child: EmptyView(
                                message: _filter == null
                                    ? 'No active alerts'
                                    : 'No ${_filter!.apiValue.toLowerCase()} alerts',
                                icon: Icons.verified_outlined,
                              ),
                            )
                          else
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
                          if (state.isLoading && alerts.isNotEmpty)
                            const Padding(
                              padding: EdgeInsets.only(top: 12),
                              child: LinearProgressIndicator(minHeight: 2),
                            ),
                        ],
                      ),
                    ),
        ),
      ],
    );
  }
}
