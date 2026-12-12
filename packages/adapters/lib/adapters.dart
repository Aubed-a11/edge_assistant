/// Lightweight infrastructure adapters for Edge Assistant.
library;

import 'package:domain/domain.dart';

export 'package:adapters/src/config/local_config_adapter.dart';
export 'package:adapters/src/device_state/android_device_state_adapter.dart';
export 'package:adapters/src/intent_classifier/rule_based_intent_classifier_adapter.dart';
export 'package:adapters/src/intents/android_phone_action_adapter.dart';
export 'package:adapters/src/tts/flutter_tts_adapter.dart';

/// Identifier of the adapters package.
const String adaptersPackageName = 'adapters';

/// Returns the dependency summary for smoke verification in I0.
String describeAdaptersPackage() =>
    '$adaptersPackageName -> $domainPackageName';
