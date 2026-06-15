import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/websocket/socket_controller.dart';
import '../features/settings/application/settings_provider.dart';
import 'router.dart';
import 'theme/app_theme.dart';

class UavTelemetryApp extends ConsumerStatefulWidget {
  const UavTelemetryApp({super.key});

  @override
  ConsumerState<UavTelemetryApp> createState() => _UavTelemetryAppState();
}

class _UavTelemetryAppState extends ConsumerState<UavTelemetryApp> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(settingsProvider.notifier).loadSaved();
      if (!mounted) return;
      ref.read(socketControllerProvider.notifier).connect();
    });
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'UAV Telemetry',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      routerConfig: router,
    );
  }
}
