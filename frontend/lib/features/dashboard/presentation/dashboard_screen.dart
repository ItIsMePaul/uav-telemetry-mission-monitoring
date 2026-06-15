import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';

import '../../../core/websocket/socket_controller.dart';
import '../../../shared/widgets/connection_banner.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_view.dart';
import '../../../shared/widgets/section_panel.dart';
import '../../alerts/application/alerts_provider.dart';
import '../../alerts/presentation/active_alerts_panel.dart';
import '../../fleet/application/fleet_provider.dart';
import '../../fleet/presentation/fleet_summary_bar.dart';
import '../../fleet/presentation/live_fleet_map.dart';
import '../../fleet/presentation/selected_drone_panel.dart';
import '../../telemetry/application/telemetry_live_provider.dart';
import '../../telemetry/domain/telemetry_point.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode(debugLabel: 'dashboard-escape-deselect');
    // Load the initial REST-backed state; live socket updates continue after.
    Future.microtask(() async {
      await ref.read(fleetProvider.future);
      await ref.read(alertsProvider.notifier).refreshActiveAlerts();
      if (!mounted) return;
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fleet = ref.watch(fleetProvider);

    return KeyboardListener(
      focusNode: _focusNode,
      onKeyEvent: (event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          ref.read(selectedDroneIdProvider.notifier).state = null;
        }
      },
      child: Column(
        children: [
          const ConnectionBanner(),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: fleet.when(
                loading: () => const LoadingView(message: 'Loading fleet'),
                error: (error, _) => ErrorView(
                  message: error.toString(),
                  onRetry: () {
                    ref.read(fleetProvider.notifier).refreshFleet();
                    ref.read(alertsProvider.notifier).refreshActiveAlerts();
                    ref.read(socketControllerProvider.notifier).connect();
                  },
                ),
                data: (state) {
                  _selectFirstDroneIfNeeded(
                    state.dronesById.values
                        .where(
                          (drone) =>
                              drone.connectionStatus != ConnectionStatus.lost,
                        )
                        .map((drone) => drone.droneId)
                        .toList(),
                  );

                  return LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth >= 1120;

                      final mapAndSelected = wide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 5,
                                  child: SizedBox(
                                    height: 660,
                                    child: SectionPanel(
                                      title: 'Live Fleet Map',
                                      icon: Icons.map_outlined,
                                      trailing: const _ShowOfflineToggle(),
                                      expandChild: true,
                                      padding: const EdgeInsets.all(12),
                                      child: LiveFleetMap(
                                        drones: state.dronesById,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  flex: 3,
                                  child: SizedBox(
                                    height: 660,
                                    child: SectionPanel(
                                      title: 'Selected Drone',
                                      icon: Icons.sensors,
                                      expandChild: true,
                                      child: SelectedDronePanel(
                                        drones: state.dronesById,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              children: [
                                SizedBox(
                                  height: 560,
                                  child: SectionPanel(
                                    title: 'Live Fleet Map',
                                    icon: Icons.map_outlined,
                                    trailing: const _ShowOfflineToggle(),
                                    expandChild: true,
                                    padding: const EdgeInsets.all(12),
                                    child: LiveFleetMap(
                                      drones: state.dronesById,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                SectionPanel(
                                  title: 'Selected Drone',
                                  icon: Icons.sensors,
                                  child: SelectedDronePanel(
                                    drones: state.dronesById,
                                  ),
                                ),
                              ],
                            );

                      return ListView(
                        children: [
                          SectionPanel(
                            title: 'Fleet Summary',
                            icon: Icons.radar,
                            child: FleetSummaryBar(summary: state.summary),
                          ),
                          const SizedBox(height: 14),
                          mapAndSelected,
                          const SizedBox(height: 14),
                          const SectionPanel(
                            title: 'Active Alerts',
                            icon: Icons.warning_amber_outlined,
                            child: ActiveAlertsPanel(maxItems: 6),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _selectFirstDroneIfNeeded(List<String> droneIds) {
    final selected = ref.read(selectedDroneIdProvider);
    if (selected != null || droneIds.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(selectedDroneIdProvider.notifier).state = droneIds.first;
    });
  }
}

class _ShowOfflineToggle extends ConsumerWidget {
  const _ShowOfflineToggle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showOffline = ref.watch(showOfflineDronesOnMapProvider);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Offline',
          style: TextStyle(fontSize: 12),
        ),
        SizedBox(
          width: 42,
          height: 28,
          child: FittedBox(
            fit: BoxFit.contain,
            child: Switch(
              value: showOffline,
              onChanged: (value) {
                ref.read(showOfflineDronesOnMapProvider.notifier).state =
                    value;
              },
            ),
          ),
        ),
      ],
    );
  }
}
