/// Lightweight infrastructure adapters for Edge Assistant.
library;

import 'package:domain/domain.dart';

export 'package:adapters/src/cloud/cloud_llm_adapter.dart';
export 'package:adapters/src/config/local_config_adapter.dart';
export 'package:adapters/src/device_state/android_device_state_adapter.dart';
export 'package:adapters/src/intent_classifier/rule_based_intent_classifier_adapter.dart';
export 'package:adapters/src/intents/android_phone_action_adapter.dart';
export 'package:adapters/src/storage/drift_benchmark_run_store.dart';
export 'package:adapters/src/storage/drift_cache_adapter.dart';
export 'package:adapters/src/storage/drift_metrics_adapter.dart';
export 'package:adapters/src/storage/drift_outbox_adapter.dart';
export 'package:adapters/src/storage/edge_assistant_database.dart';
export 'package:adapters/src/supabase/supabase_measurement_store_adapter.dart';
export 'package:adapters/src/supabase/supabase_runtime_config.dart';
export 'package:adapters/src/tts/flutter_tts_adapter.dart';

/// Identifier of the adapters package.
const String adaptersPackageName = 'adapters';

/// Returns the dependency summary for smoke verification in I0.
String describeAdaptersPackage() =>
    '$adaptersPackageName -> $domainPackageName';
