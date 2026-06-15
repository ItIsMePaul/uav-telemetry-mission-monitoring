import 'package:flutter/material.dart';

class LoadingView extends StatelessWidget {
  const LoadingView({this.message = 'Loading', super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
          const SizedBox(height: 12),
          Text(message),
        ],
      ),
    );
  }
}
