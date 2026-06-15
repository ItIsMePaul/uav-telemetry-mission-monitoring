import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/websocket/socket_controller.dart';
import '../../../shared/widgets/section_panel.dart';
import '../application/settings_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final TextEditingController _backendUrlController;
  late final TextEditingController _websocketUrlController;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider);
    _backendUrlController = TextEditingController(
      text: settings.backendBaseUrl,
    );
    _websocketUrlController = TextEditingController(
      text: settings.websocketUrl,
    );

    // Load saved values after first paint so startup stays quick.
    Future.microtask(() async {
      await ref.read(settingsProvider.notifier).loadSaved();
      if (!mounted) return;
      final saved = ref.read(settingsProvider);
      _backendUrlController.text = saved.backendBaseUrl;
      _websocketUrlController.text = saved.websocketUrl;
    });
  }

  @override
  void dispose() {
    _backendUrlController.dispose();
    _websocketUrlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);

    return Padding(
      padding: const EdgeInsets.all(18),
      child: ListView(
        children: [
          SectionPanel(
            title: 'Backend Connection',
            icon: Icons.settings_ethernet,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _backendUrlController,
                  decoration: const InputDecoration(
                    labelText: 'REST API URL',
                    prefixIcon: Icon(Icons.http),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _websocketUrlController,
                  decoration: const InputDecoration(
                    labelText: 'WebSocket URL',
                    prefixIcon: Icon(Icons.sensors),
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      onPressed: () async {
                        await ref
                            .read(settingsProvider.notifier)
                            .updateBackendUrl(_backendUrlController.text);
                        await ref
                            .read(settingsProvider.notifier)
                            .updateWebsocketUrl(_websocketUrlController.text);
                      },
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('Save URLs'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        ref.read(socketControllerProvider.notifier).connect();
                      },
                      icon: const Icon(Icons.power_settings_new),
                      label: const Text('Reconnect Socket'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SectionPanel(
            title: 'Demo Mode',
            icon: Icons.science_outlined,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Simulator demo mode'),
              subtitle: const Text(
                'Keeps the app optimized for local simulator/backend demos.',
              ),
              value: settings.demoMode,
              onChanged: (value) {
                ref.read(settingsProvider.notifier).updateDemoMode(value);
              },
            ),
          ),
        ],
      ),
    );
  }
}
