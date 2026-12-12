/// In-memory fake implementation of [TextToSpeechPort].
library;

import 'package:domain/src/common/failure.dart';
import 'package:domain/src/common/result.dart';
import 'package:domain/src/ports/text_to_speech_port.dart';

/// Fake [TextToSpeechPort] recording spoken sentences and stop calls.
class FakeTextToSpeechPort implements TextToSpeechPort {
  /// Creates a [FakeTextToSpeechPort].
  new({this.forcedFailure});

  /// Sentences passed to [speak] in order.
  final List<String> spokenSentences = [];

  /// Optional failure returned by [speak] or [stop].
  Failure? forcedFailure;

  int _stopCount = 0;

  /// Number of times [stop] was invoked.
  int get stopCount => _stopCount;

  @override
  Future<Result<void>> speak(String sentence) async {
    final failure = forcedFailure;
    if (failure != null) return Err(failure);
    spokenSentences.add(sentence);
    return const Success(null);
  }

  @override
  Future<Result<void>> stop() async {
    _stopCount++;
    final failure = forcedFailure;
    if (failure != null) return Err(failure);
    return const Success(null);
  }
}
