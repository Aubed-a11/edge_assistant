/// Complete assistant answer entity including provenance and metrics.
library;

import 'package:domain/src/common/uuid_v7.dart';
import 'package:domain/src/entities/provenance.dart';
import 'package:domain/src/entities/route_decision.dart';
import 'package:meta/meta.dart';

/// Final response produced by `AskQuestion`.
@immutable
class Answer {
  /// Creates an [Answer].
  const new({
    required this.id,
    required this.text,
    required this.provenance,
    required this.routeDecision,
    required this.firstTokenMs,
    required this.totalMs,
    required this.generatedTokens,
    required this.tokensPerSecond,
    this.serverDurationMs,
    this.bytesSentToCloud = 0,
  });

  /// Chronological UUIDv7 identifier of this answer.
  final UuidV7 id;

  /// Full generated response text.
  final String text;

  /// Execution provenance (local, cloud, or fallback).
  final Provenance provenance;

  /// Routing decision and evaluated rule trace.
  final RouteDecision routeDecision;

  /// Latency in milliseconds until the first non-empty token.
  final int firstTokenMs;

  /// Total inference duration in milliseconds.
  final int totalMs;

  /// Number of generated tokens.
  final int generatedTokens;

  /// Generation throughput in tokens per second (`t/s`).
  final double tokensPerSecond;

  /// Optional compute time reported by the cloud server in milliseconds.
  final int? serverDurationMs;

  /// Payload bytes sent off-device (`0` whenever kept local).
  final int bytesSentToCloud;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Answer &&
          other.id == id &&
          other.text == text &&
          other.provenance == provenance &&
          other.routeDecision == routeDecision &&
          other.firstTokenMs == firstTokenMs &&
          other.totalMs == totalMs &&
          other.generatedTokens == generatedTokens &&
          other.tokensPerSecond == tokensPerSecond &&
          other.serverDurationMs == serverDurationMs &&
          other.bytesSentToCloud == bytesSentToCloud);

  @override
  int get hashCode => Object.hash(
        id,
        text,
        provenance,
        routeDecision,
        firstTokenMs,
        totalMs,
        generatedTokens,
        tokensPerSecond,
        serverDurationMs,
        bytesSentToCloud,
      );

  @override
  String toString() =>
      'Answer(id: $id, provenance: $provenance, firstTokenMs: $firstTokenMs, '
      'tps: ${tokensPerSecond.toStringAsFixed(1)})';
}
