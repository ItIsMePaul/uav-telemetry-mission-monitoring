import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSettings {
  const AppSettings({
    required this.backendBaseUrl,
    required this.websocketUrl,
    required this.darkMode,
    required this.demoMode,
    required this.maxRoutePointsPerDrone,
  });

  final String backendBaseUrl;
  final String websocketUrl;
  final bool darkMode;
  final bool demoMode;
  final int maxRoutePointsPerDrone;

  AppSettings copyWith({
    String? backendBaseUrl,
    String? websocketUrl,
    bool? darkMode,
    bool? demoMode,
    int? maxRoutePointsPerDrone,
  }) {
    return AppSettings(
      backendBaseUrl: backendBaseUrl ?? this.backendBaseUrl,
      websocketUrl: websocketUrl ?? this.websocketUrl,
      darkMode: darkMode ?? this.darkMode,
      demoMode: demoMode ?? this.demoMode,
      maxRoutePointsPerDrone:
          maxRoutePointsPerDrone ?? this.maxRoutePointsPerDrone,
    );
  }
}

final settingsProvider =
    NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);

class SettingsNotifier extends Notifier<AppSettings> {
  static const _backendUrlKey = 'backendBaseUrl';
  static const _websocketUrlKey = 'websocketUrl';
  static const _demoModeKey = 'demoMode';

  @override
  AppSettings build() {
    // Start with defaults; Settings loads saved preferences after first paint.
    return const AppSettings(
      backendBaseUrl: 'http://localhost:3000',
      websocketUrl: 'http://localhost:3000',
      darkMode: true,
      demoMode: true,
      maxRoutePointsPerDrone: 1000,
    );
  }

  Future<void> loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    state = state.copyWith(
      backendBaseUrl: prefs.getString(_backendUrlKey) ?? state.backendBaseUrl,
      websocketUrl: prefs.getString(_websocketUrlKey) ?? state.websocketUrl,
      demoMode: prefs.getBool(_demoModeKey) ?? state.demoMode,
    );
  }

  Future<void> updateBackendUrl(String value) async {
    state = state.copyWith(backendBaseUrl: value.trim());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_backendUrlKey, state.backendBaseUrl);
  }

  Future<void> updateWebsocketUrl(String value) async {
    state = state.copyWith(websocketUrl: value.trim());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_websocketUrlKey, state.websocketUrl);
  }

  Future<void> updateDemoMode(bool value) async {
    state = state.copyWith(demoMode: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_demoModeKey, value);
  }
}
