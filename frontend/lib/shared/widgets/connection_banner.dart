import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_colors.dart';
import '../../core/websocket/socket_controller.dart';

class ConnectionBanner extends ConsumerWidget {
  const ConnectionBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final socketState = ref.watch(socketControllerProvider);
    final color = switch (socketState.phase) {
      SocketConnectionPhase.connected => AppColors.green,
      SocketConnectionPhase.connecting => AppColors.amber,
      SocketConnectionPhase.disconnected => AppColors.textMuted,
      SocketConnectionPhase.error => AppColors.red,
    };

    final label = switch (socketState.phase) {
      SocketConnectionPhase.connected => 'WebSocket connected',
      SocketConnectionPhase.connecting => 'WebSocket connecting',
      SocketConnectionPhase.disconnected => 'WebSocket disconnected',
      SocketConnectionPhase.error => 'WebSocket error',
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        border: Border(
          bottom: BorderSide(color: color.withValues(alpha: 0.35)),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.circle, color: color, size: 10),
          const SizedBox(width: 10),
          Expanded(child: Text(label)),
          if (socketState.error != null)
            Flexible(
              child: Text(
                socketState.error!,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: const TextStyle(color: AppColors.textMuted),
              ),
            ),
        ],
      ),
    );
  }
}
