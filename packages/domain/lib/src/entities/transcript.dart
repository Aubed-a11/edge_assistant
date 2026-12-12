/// Speech transcription and wake-word event value objects.
library;

import 'package:meta/meta.dart';

/// Partial or final speech-to-text transcript emitted during listening.
@immutable
class Transcript {
  /// Creates a [Transcript].
  const new({
    required this.text,
    required this.isFinal,
    this.confidence = 1.0,
  });

  /// Transcribed text accumulated so far.
  final String text;

  /// Whether this is the final recognized utterance.
  final bool isFinal;

  /// Recognition confidence in `[0.0, 1.0]`.
  final double confidence;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Transcript &&
          other.text == text &&
          other.isFinal == isFinal &&
          other.confidence == confidence);

  @override
  int get hashCode => Object.hash(text, isFinal, confidence);

  @override
  String toString() =>
      'Transcript(isFinal: $isFinal, confidence: $confidence, text: "$text")';
}

/// Wake-word detection event emitted by `WakeWordPort`.
@immutable
class WakeEvent {
  /// Creates a [WakeEvent].
  const new({
    required this.timestamp,
    required this.keyword,
    this.confidence = 1.0,
  });

  /// UTC timestamp when the wake word was detected.
  final DateTime timestamp;

  /// Detected wake keyword.
  final String keyword;

  /// Detection confidence in `[0.0, 1.0]`.
  final double confidence;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WakeEvent &&
          other.timestamp == timestamp &&
          other.keyword == keyword &&
          other.confidence == confidence);

  @override
  int get hashCode => Object.hash(timestamp, keyword, confidence);

  @override
  String toString() =>
      'WakeEvent(keyword: "$keyword", confidence: $confidence)';
}
