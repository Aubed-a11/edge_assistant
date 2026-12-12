/// User utterance entity representing spoken or typed input.
library;

import 'package:domain/src/common/uuid_v7.dart';
import 'package:meta/meta.dart';

/// User request captured by voice or text input.
@immutable
class Utterance {
  /// Creates an [Utterance].
  const new({
    required this.id,
    required this.text,
    required this.timestamp,
    this.isVoice = true,
  });

  /// Chronological UUIDv7 identifier for this utterance.
  final UuidV7 id;

  /// Raw text content of the user request.
  final String text;

  /// UTC timestamp when the utterance was captured.
  final DateTime timestamp;

  /// Whether the utterance originated from speech-to-text.
  final bool isVoice;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Utterance &&
          other.id == id &&
          other.text == text &&
          other.timestamp == timestamp &&
          other.isVoice == isVoice);

  @override
  int get hashCode => Object.hash(id, text, timestamp, isVoice);

  @override
  String toString() => 'Utterance(id: $id, isVoice: $isVoice, text: "$text")';
}
