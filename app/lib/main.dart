/// Composition root entry point for Edge Assistant.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Launches the Edge Assistant application.
void main() => runApp(const ProviderScope(child: EdgeAssistantApp()));

/// Root application widget for Edge Assistant.
class EdgeAssistantApp extends StatelessWidget {
  /// Creates an [EdgeAssistantApp].
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Edge Assistant',
      theme: ThemeData.dark(),
      home: const Scaffold(
        body: Center(
          child: Text('Edge Assistant'),
        ),
      ),
    );
  }
}
