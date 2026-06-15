import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/settings/application/settings_provider.dart';

final dioProvider = Provider<Dio>((ref) {
  final settings = ref.watch(settingsProvider);

  final dio = Dio(
    BaseOptions(
      baseUrl: settings.backendBaseUrl,
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 10),
      headers: const {'Content-Type': 'application/json'},
    ),
  );

  // Keep logs concise: response bodies can become large for mission telemetry.
  dio.interceptors.add(LogInterceptor(requestBody: true, responseBody: false));
  return dio;
});
