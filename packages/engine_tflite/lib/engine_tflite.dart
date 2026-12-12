/// User-owned TFLite vision engine adapter for Edge Assistant.
library;

import 'package:domain/domain.dart';

/// Identifier of the TFLite engine package.
const String engineTflitePackageName = 'engine_tflite';

/// Returns the dependency summary for smoke verification in I0.
String describeEngineTfliteAdapter() =>
    '$engineTflitePackageName -> $domainPackageName';
