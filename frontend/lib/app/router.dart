import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/alerts/presentation/alerts_screen.dart';
import '../features/dashboard/presentation/dashboard_screen.dart';
import '../features/fleet/presentation/fleet_screen.dart';
import '../features/missions/presentation/mission_details_screen.dart';
import '../features/missions/presentation/mission_history_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../shared/widgets/app_scaffold.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      ShellRoute(
        builder: (context, state, child) => AppScaffold(child: child),
        routes: [
          GoRoute(
            path: '/',
            name: 'dashboard',
            builder: (context, state) => const DashboardScreen(),
          ),
          GoRoute(
            path: '/fleet',
            name: 'fleet',
            builder: (context, state) => const FleetScreen(),
          ),
          GoRoute(
            path: '/alerts',
            name: 'alerts',
            builder: (context, state) => const AlertsScreen(),
          ),
          GoRoute(
            path: '/missions',
            name: 'missions',
            builder: (context, state) => const MissionHistoryScreen(),
          ),
          GoRoute(
            path: '/missions/:missionId',
            name: 'mission-details',
            builder: (context, state) {
              return MissionDetailsScreen(
                missionId: state.pathParameters['missionId']!,
              );
            },
          ),
          GoRoute(
            path: '/settings',
            name: 'settings',
            builder: (context, state) => const SettingsScreen(),
          ),
        ],
      ),
    ],
  );
});
