/// Local Vosk speech-to-text engine adapter for Edge Assistant.
library;

import 'package:domain/domain.dart';

/// Identifier of the Vosk engine package.
const String engineVoskPackageName = 'engine_vosk';

/// Returns the dependency summary for smoke verification in I0.
String describeEngineVoskAdapter() =>
    '$engineVoskPackageName -> $domainPackageName';
