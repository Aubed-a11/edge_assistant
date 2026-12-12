/// Intent classification result separating commands from LLM questions.
library;

import 'package:domain/src/entities/command.dart';
import 'package:meta/meta.dart';

/// High-level intent category.
enum IntentKind {
  /// Direct phone command handled without invoking the LLM.
  command,

  /// General question routed to local or cloud LLM.
  question,
}

/// Classification outcome produced by `IntentClassifierPort`.
@immutable
class Intent {
  /// Creates an [Intent].
  const new({
    required this.kind,
    this.confidence = 1.0,
    this.command,
    this.matchedRule,
  });

  /// Whether the utterance is a phone [IntentKind.command] or a question.
  final IntentKind kind;

  /// Classification confidence in `[0.0, 1.0]`.
  final double confidence;

  /// Extracted command when [kind] is [IntentKind.command].
  final Command? command;

  /// Optional identifier of the rule that matched.
  final String? matchedRule;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Intent &&
          other.kind == kind &&
          other.confidence == confidence &&
          other.command == command &&
          other.matchedRule == matchedRule);

  @override
  int get hashCode => Object.hash(kind, confidence, command, matchedRule);

  @override
  String toString() =>
      'Intent(kind: $kind, confidence: $confidence, command: $command)';
}
