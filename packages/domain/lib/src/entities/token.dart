/// Streamed LLM token chunk entity.
library;

import 'package:domain/src/entities/provenance.dart';
import 'package:meta/meta.dart';

/// Incremental token or chunk emitted by `LlmPort.generate`.
@immutable
class Token {
  /// Creates a [Token].
  const new({
    required this.text,
    required this.index,
    this.isFinal = false,
    this.elapsedMs = 0,
    this.serverDurationMs,
    this.provenance,
  });

  /// Incremental text delta produced at this step.
  final String text;

  /// Zero-based sequential token index within the generation stream.
  final int index;

  /// Whether this event closes the generation stream.
  final bool isFinal;

  /// Elapsed milliseconds from inference start to this token.
  final int elapsedMs;

  /// Optional server compute duration reported by the cloud proxy.
  final int? serverDurationMs;

  /// Optional effective execution provenance (set e.g. on local fallback).
  final Provenance? provenance;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Token &&
          other.text == text &&
          other.index == index &&
          other.isFinal == isFinal &&
          other.elapsedMs == elapsedMs &&
          other.serverDurationMs == serverDurationMs &&
          other.provenance == provenance);

  @override
  int get hashCode => Object.hash(
        text,
        index,
        isFinal,
        elapsedMs,
        serverDurationMs,
        provenance,
      );

  @override
  String toString() =>
      'Token(index: $index, isFinal: $isFinal, text: "$text")';
}
