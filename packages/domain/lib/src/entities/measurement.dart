/// Measurement, outbox, and benchmark run telemetry entities (US-T1/T3/A7).
library;

import 'package:domain/src/common/uuid_v7.dart';
import 'package:domain/src/entities/device_state.dart';
import 'package:domain/src/entities/provenance.dart';
import 'package:domain/src/entities/route_decision.dart';
import 'package:meta/meta.dart';

/// Use case recorded on each inference measurement.
enum UseCaseType {
  /// Voice/text question answered by an LLM.
  askQuestion,

  /// Phone intent command executed directly without LLM.
  executeCommand,

  /// Classification via `VisionPort`.
  classifyImage,

  /// Automated local-vs-cloud benchmark series.
  benchmark,
}

/// Synchronization status of an [OutboxEntry].
enum OutboxStatus {
  /// Waiting for Wi-Fi / retry window to sync to Supabase.
  pending,

  /// Confirmed stored by the remote backend.
  sent,

  /// Exceeded retry budget (10 attempts) and excluded from automatic retries.
  failedPermanent,
}

/// Lifecycle status of a benchmark run in `benchmark_runs` (US-T4).
enum BenchmarkRunStatus {
  /// Benchmark run currently executing; sync is paused.
  running,

  /// Benchmark run finished; read-only Streamlit back-office shows it.
  completed,

  /// Benchmark run aborted by user cancellation.
  cancelled,

  /// Benchmark run terminated due to an unrecoverable error.
  failed,
}

/// Complete telemetry record captured per inference (US-T1).
@immutable
class Measurement {
  /// Creates a [Measurement].
  const new({
    required this.id,
    required this.useCase,
    required this.provenance,
    required this.model,
    required this.quantization,
    required this.threads,
    required this.firstTokenMs,
    required this.totalMs,
    required this.generatedTokens,
    required this.tokensPerSecond,
    required this.network,
    required this.thermal,
    required this.routingRule,
    this.serverDurationMs,
    this.benchmarkRunId,
    this.bytesSentToCloud = 0,
  });

  /// Deserializes a [Measurement] from a JSON payload map.
  factory fromJson(Map<String, Object?> json) => Measurement(
        id: UuidV7.parse(json['id']! as String),
        useCase: UseCaseType.values.byName(json['useCase']! as String),
        provenance: Provenance.values.byName(json['provenance']! as String),
        model: json['model']! as String,
        quantization: json['quantization']! as String,
        threads: (json['threads']! as num).toInt(),
        firstTokenMs: (json['firstTokenMs']! as num).toInt(),
        totalMs: (json['totalMs']! as num).toInt(),
        generatedTokens: (json['generatedTokens']! as num).toInt(),
        tokensPerSecond: (json['tokensPerSecond']! as num).toDouble(),
        serverDurationMs: (json['serverDurationMs'] as num?)?.toInt(),
        network: NetworkType.values.byName(json['network']! as String),
        thermal: ThermalState.values.byName(json['thermal']! as String),
        routingRule: RoutingRule.values.byName(json['routingRule']! as String),
        benchmarkRunId: json['benchmarkRunId'] == null
            ? null
            : UuidV7.parse(json['benchmarkRunId']! as String),
        bytesSentToCloud: (json['bytesSentToCloud'] as num?)?.toInt() ?? 0,
      );

  /// Chronological UUIDv7 primary key used for idempotent Supabase upserts.
  final UuidV7 id;

  /// Use case that produced this inference.
  final UseCaseType useCase;

  /// Execution provenance (local, cloud, or fallback).
  final Provenance provenance;

  /// Model name (e.g. `Qwen3.5-0.8B` or `EfficientNet-Lite0`).
  final String model;

  /// Quantization or precision label (e.g. `Q4_K_M`, `F16`, `int8`).
  final String quantization;

  /// Number of CPU threads configured for inference.
  final int threads;

  /// Time to first token in milliseconds (`1er mot`).
  final int firstTokenMs;

  /// Total inference duration in milliseconds (excludes SQLite and network I/O).
  final int totalMs;

  /// Total tokens generated.
  final int generatedTokens;

  /// Throughput in tokens per second (`t/s`).
  final double tokensPerSecond;

  /// Server compute duration in milliseconds when run in the cloud.
  final int? serverDurationMs;

  /// Network connectivity observed when inference ran.
  final NetworkType network;

  /// Thermal state observed when inference ran.
  final ThermalState thermal;

  /// Decisive routing rule that chose execution provenance.
  final RoutingRule routingRule;

  /// Optional benchmark series identifier when executed in test mode.
  final UuidV7? benchmarkRunId;

  /// Payload bytes transmitted off-device (`0` for local runs).
  final int bytesSentToCloud;

  /// Serializes this [Measurement] to a JSON-compatible map.
  Map<String, Object?> toJson() => {
        'id': id.value,
        'useCase': useCase.name,
        'provenance': provenance.name,
        'model': model,
        'quantization': quantization,
        'threads': threads,
        'firstTokenMs': firstTokenMs,
        'totalMs': totalMs,
        'generatedTokens': generatedTokens,
        'tokensPerSecond': tokensPerSecond,
        'serverDurationMs': serverDurationMs,
        'network': network.name,
        'thermal': thermal.name,
        'routingRule': routingRule.name,
        'benchmarkRunId': benchmarkRunId?.value,
        'bytesSentToCloud': bytesSentToCloud,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Measurement &&
          other.id == id &&
          other.useCase == useCase &&
          other.provenance == provenance &&
          other.model == model &&
          other.quantization == quantization &&
          other.threads == threads &&
          other.firstTokenMs == firstTokenMs &&
          other.totalMs == totalMs &&
          other.generatedTokens == generatedTokens &&
          other.tokensPerSecond == tokensPerSecond &&
          other.serverDurationMs == serverDurationMs &&
          other.network == network &&
          other.thermal == thermal &&
          other.routingRule == routingRule &&
          other.benchmarkRunId == benchmarkRunId &&
          other.bytesSentToCloud == bytesSentToCloud);

  @override
  int get hashCode => Object.hash(
        id,
        useCase,
        provenance,
        model,
        quantization,
        threads,
        firstTokenMs,
        totalMs,
        generatedTokens,
        tokensPerSecond,
        serverDurationMs,
        network,
        thermal,
        routingRule,
        benchmarkRunId,
        bytesSentToCloud,
      );

  @override
  String toString() =>
      'Measurement(id: $id, useCase: $useCase, provenance: $provenance, '
      'totalMs: $totalMs, tps: ${tokensPerSecond.toStringAsFixed(1)})';
}

/// Outbox queue record tracking pending sync attempts for a [Measurement].
@immutable
class OutboxEntry {
  /// Creates an [OutboxEntry].
  const new({
    required this.id,
    required this.measurement,
    required this.createdAt,
    this.attemptCount = 0,
    this.nextRetryAt,
    this.lastError,
    this.status = OutboxStatus.pending,
  });

  /// Identifier matching [measurement].id.
  final UuidV7 id;

  /// Measurement waiting to be synced.
  final Measurement measurement;

  /// UTC timestamp when the outbox entry was created.
  final DateTime createdAt;

  /// Number of failed sync attempts so far.
  final int attemptCount;

  /// Earliest UTC timestamp for the next retry attempt.
  final DateTime? nextRetryAt;

  /// Last failure message recorded during sync.
  final String? lastError;

  /// Current synchronization status.
  final OutboxStatus status;

  /// Returns a copy with overridden fields.
  OutboxEntry copyWith({
    int? attemptCount,
    DateTime? nextRetryAt,
    String? lastError,
    OutboxStatus? status,
  }) =>
      OutboxEntry(
        id: id,
        measurement: measurement,
        createdAt: createdAt,
        attemptCount: attemptCount ?? this.attemptCount,
        nextRetryAt: nextRetryAt ?? this.nextRetryAt,
        lastError: lastError ?? this.lastError,
        status: status ?? this.status,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OutboxEntry &&
          other.id == id &&
          other.measurement == measurement &&
          other.createdAt == createdAt &&
          other.attemptCount == attemptCount &&
          other.nextRetryAt == nextRetryAt &&
          other.lastError == lastError &&
          other.status == status);

  @override
  int get hashCode => Object.hash(
        id,
        measurement,
        createdAt,
        attemptCount,
        nextRetryAt,
        lastError,
        status,
      );

  @override
  String toString() =>
      'OutboxEntry(id: $id, status: $status, attempts: $attemptCount)';
}

/// Metadata tracking an automated test-mode benchmark run.
@immutable
class BenchmarkRun {
  /// Creates a [BenchmarkRun].
  const new({
    required this.id,
    required this.startedAt,
    required this.status,
    required this.totalQuestions,
    this.completedQuestions = 0,
    this.completedAt,
  });

  /// Chronological UUIDv7 identifier of this benchmark run.
  final UuidV7 id;

  /// UTC start timestamp.
  final DateTime startedAt;

  /// Current lifecycle status.
  final BenchmarkRunStatus status;

  /// Total number of questions in the benchmark suite.
  final int totalQuestions;

  /// Number of questions processed so far.
  final int completedQuestions;

  /// UTC completion timestamp once finished or cancelled.
  final DateTime? completedAt;

  /// Returns a copy with overridden fields.
  BenchmarkRun copyWith({
    BenchmarkRunStatus? status,
    int? completedQuestions,
    DateTime? completedAt,
  }) =>
      BenchmarkRun(
        id: id,
        startedAt: startedAt,
        status: status ?? this.status,
        totalQuestions: totalQuestions,
        completedQuestions: completedQuestions ?? this.completedQuestions,
        completedAt: completedAt ?? this.completedAt,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BenchmarkRun &&
          other.id == id &&
          other.startedAt == startedAt &&
          other.status == status &&
          other.totalQuestions == totalQuestions &&
          other.completedQuestions == completedQuestions &&
          other.completedAt == completedAt);

  @override
  int get hashCode => Object.hash(
        id,
        startedAt,
        status,
        totalQuestions,
        completedQuestions,
        completedAt,
      );

  @override
  String toString() =>
      'BenchmarkRun(id: $id, status: $status, '
      'progress: $completedQuestions/$totalQuestions)';
}
