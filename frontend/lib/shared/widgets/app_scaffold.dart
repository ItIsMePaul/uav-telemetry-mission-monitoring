import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_colors.dart';

class AppScaffold extends StatelessWidget {
  const AppScaffold({required this.child, super.key});

  final Widget child;

  static const _destinations = [
    _NavItem('/', 'Dashboard', Icons.dashboard_outlined),
    _NavItem('/fleet', 'Fleet', Icons.radar_outlined),
    _NavItem('/alerts', 'Alerts', Icons.warning_amber_outlined),
    _NavItem('/missions', 'Missions', Icons.route_outlined),
    _NavItem('/settings', 'Settings', Icons.tune_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
    final selectedIndex = _selectedIndex(location);

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 760) {
            return Column(
              children: [
                Expanded(child: child),
                NavigationBar(
                  height: 58,
                  selectedIndex: selectedIndex,
                  onDestinationSelected: (index) {
                    context.go(_destinations[index].path);
                  },
                  destinations: [
                    for (final item in _destinations)
                      NavigationDestination(
                        icon: Icon(item.icon),
                        label: item.label,
                      ),
                  ],
                ),
              ],
            );
          }

          return Row(
            children: [
              NavigationRail(
                minWidth: 68,
                minExtendedWidth: 68,
                selectedIndex: selectedIndex,
                onDestinationSelected: (index) {
                  context.go(_destinations[index].path);
                },
                labelType: NavigationRailLabelType.all,
                leading: const Padding(
                  padding: EdgeInsets.only(top: 8, bottom: 14),
                  child: _AppMark(),
                ),
                destinations: [
                  for (final item in _destinations)
                    NavigationRailDestination(
                      icon: Icon(item.icon),
                      label: Text(item.label),
                    ),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: child),
            ],
          );
        },
      ),
    );
  }

  int _selectedIndex(String location) {
    if (location.startsWith('/fleet')) return 1;
    if (location.startsWith('/alerts')) return 2;
    if (location.startsWith('/missions')) return 3;
    if (location.startsWith('/settings')) return 4;
    return 0;
  }
}

class _NavItem {
  const _NavItem(this.path, this.label, this.icon);

  final String path;
  final String label;
  final IconData icon;
}

class _AppMark extends StatelessWidget {
  const _AppMark();

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Project status',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _showProjectInfoDialog(context),
          child: Container(
            width: 44,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.surfaceAlt,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
            child: const Icon(Icons.flight_takeoff, color: AppColors.cyan),
          ),
        ),
      ),
    );
  }

  void _showProjectInfoDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          surfaceTintColor: Colors.transparent,
          title: const Row(
            children: [
              Icon(Icons.flight_takeoff, color: AppColors.cyan),
              SizedBox(width: 10),
              Text('UAV Telemetry'),
            ],
          ),
          content: const SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _InfoLine(
                  icon: Icons.sensors,
                  label: 'Live simulator telemetry',
                  value: 'Socket stream',
                ),
                SizedBox(height: 12),
                _InfoLine(
                  icon: Icons.storage,
                  label: 'Backend',
                  value: 'NestJS + PostgreSQL',
                ),
                SizedBox(height: 12),
                _InfoLine(
                  icon: Icons.map_outlined,
                  label: 'Map',
                  value: 'Live fleet tracking',
                ),
                SizedBox(height: 12),
                _InfoLine(
                  icon: Icons.keyboard,
                  label: 'Dashboard',
                  value: 'Esc clears selected drone',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.cyan, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: AppColors.textMuted),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
