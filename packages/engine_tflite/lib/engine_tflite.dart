/// User-owned TFLite vision engine adapter for Edge Assistant.
library;

import 'package:domain/domain.dart';

export 'package:engine_tflite/src/tflite_vision_adapter.dart';
export 'package:engine_tflite/src/tflite_vision_client.dart';

/// Identifier of the TFLite engine package.
const String engineTflitePackageName = 'engine_tflite';

/// Returns the dependency summary for smoke verification in I0.
String describeEngineTfliteAdapter() =>
    '$engineTflitePackageName -> $domainPackageName';
