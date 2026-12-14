/// Application entry point wired via `edge_assistant_bootstrap.dart`.
library;

import 'package:adapters/adapters.dart';
import 'package:edge_assistant/src/bootstrap/edge_assistant_bootstrap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

export 'package:edge_assistant/src/bootstrap/edge_assistant_bootstrap.dart';

const bool _useFakeAdapters = bool.fromEnvironment('EDGE_USE_FAKES');

/// Launches Edge Assistant using real local engines, Drift WAL SQLite, and
/// background WorkManager sync (or fakes if `EDGE_USE_FAKES=true`).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (_useFakeAdapters) {
    runApp(buildFakeEdgeAssistantScope());
    return;
  }

  final supabaseCfg = SupabaseRuntimeConfig.fromEnvironment();
  if (supabaseCfg.isConfigured) {
    try {
      await Supabase.initialize(
        url: supabaseCfg.url,
        publishableKey: supabaseCfg.anonKey,
      );
    } on Object {
      // Cold launch must never fail when offline or misconfigured.
    }
  }

  final database = await EdgeAssistantDatabase.openDefault();
  final scope = await buildLocalEnginesEdgeAssistantScope(
    databaseOverride: database,
    enableBackgroundSync: true,
    enableNativeDeviceBridges: true,
  );

  runApp(scope);
}
