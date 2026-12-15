/// Local Vosk speech-to-text engine adapter for Edge Assistant.
library;

import 'package:domain/domain.dart';

export 'package:engine_vosk/src/vosk_channel_client.dart';
export 'package:engine_vosk/src/vosk_speech_to_text_adapter.dart';
export 'package:engine_vosk/src/vosk_wake_word_adapter.dart';
export 'package:engine_vosk/src/wake_word_matcher.dart';

/// Identifier of the Vosk engine package.
const String engineVoskPackageName = 'engine_vosk';

/// Returns the dependency summary for smoke verification in I0.
String describeEngineVoskAdapter() =>
    '$engineVoskPackageName -> $domainPackageName';
