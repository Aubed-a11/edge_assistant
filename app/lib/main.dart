/// Application entry point wired via `edge_assistant_bootstrap.dart`.
library;

import 'package:edge_assistant/src/bootstrap/edge_assistant_bootstrap.dart';
import 'package:material_ui/material_ui.dart';

export 'package:edge_assistant/src/bootstrap/edge_assistant_bootstrap.dart';

const bool _useFakeAdapters = bool.fromEnvironment('EDGE_USE_FAKES');

/// Launches Edge Assistant using real local engines (or fakes if flagged).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final scope = _useFakeAdapters
      ? buildFakeEdgeAssistantScope()
      : await buildLocalEnginesEdgeAssistantScope();

  runApp(scope);
}
