/// Use case synchronizing outbox measurement batches to Supabase (US-T3).
library;

import 'dart:math';

import 'package:domain/domain.dart';

/// Outcome summary of a [SyncMeasurements.execute] run.
final class SyncResult {
  /// Creates a [SyncResult].
  const new({
    required this.syncedCount,
    required this.failedCount,
    required this.permanentlyFailedCount,
    this.skippedReason,
  });

  /// Number of outbox entries confirmed uploaded and marked sent.
  final int syncedCount;

  /// Number of outbox entries scheduled for retry with exponential backoff.
  final int failedCount;

  /// Number of outbox entries marked permanently failed (attempt 10).
  final int permanentlyFailedCount;

  /// Non-null reason when sync was skipped (e.g. `benchmark_running`).
  final String? skippedReason;
}

/// Outbox synchronization linking [OutboxPort] and
/// [RemoteMeasurementStorePort].
///
/// Marks entries sent only after remote confirmation; on failure schedules
/// exponential backoff (30 s base, doubled per failure, capped at 1 h,
/// jittered) and marks entries permanently failed after 10 attempts.
class SyncMeasurements {
  /// Creates a [SyncMeasurements] use case.
  new({
    required this._outboxPort,
    required this._remoteStore,
    required this._deviceStatePort,
    required this._configPort,
    DateTime Function()? now,
    Random? random,
  }) : _now = now ?? _defaultNow,
       _random = random ?? Random.secure();

  /// Maximum retry attempts before marking an entry permanently failed.
  static const int maxAttempts = 10;

  /// Base retry delay in seconds (`30 s`).
  static const int baseDelaySeconds = 30;

  /// Maximum retry delay in seconds (`1 h = 3600 s`).
  static const int maxDelaySeconds = 3600;

  final OutboxPort _outboxPort;
  final RemoteMeasurementStorePort _remoteStore;
  final DeviceStatePort _deviceStatePort;
  final ConfigPort _configPort;
  final DateTime Function() _now;
  final Random _random;

  static DateTime _defaultNow() => DateTime.now().toUtc();

  /// Synchronizes one batch if connectivity and benchmark constraints permit.
  ///
  /// When `ignoreBackoff` is `true` (explicit user trigger), entries still
  /// within their exponential backoff window are included in the batch.
  Future<Result<SyncResult>> execute({
    bool isBenchmarkRunning = false,
    bool allowCellular = false,
    bool ignoreBackoff = false,
  }) async {
    if (isBenchmarkRunning) {
      return const Success(
        SyncResult(
          syncedCount: 0,
          failedCount: 0,
          permanentlyFailedCount: 0,
          skippedReason: 'benchmark_running',
        ),
      );
    }

    final stateResult = await _deviceStatePort.current();
    if (stateResult case Err<DeviceState>(:final failure)) {
      return Err(failure);
    }
    final deviceState = (stateResult as Success<DeviceState>).value;

    if (!deviceState.hasNetwork) {
      return const Success(
        SyncResult(
          syncedCount: 0,
          failedCount: 0,
          permanentlyFailedCount: 0,
          skippedReason: 'offline',
        ),
      );
    }

    if (!allowCellular && deviceState.network != NetworkType.wifi) {
      return const Success(
        SyncResult(
          syncedCount: 0,
          failedCount: 0,
          permanentlyFailedCount: 0,
          skippedReason: 'not_on_wifi',
        ),
      );
    }

    final configResult = await _configPort.current();
    if (configResult case Err<Config>(:final failure)) {
      return Err(failure);
    }
    final config = (configResult as Success<Config>).value;

    final currentTime = _now().toUtc();
    final batchCutoff = ignoreBackoff
        ? currentTime.add(const Duration(seconds: maxDelaySeconds + 60))
        : currentTime;
    final batchResult = await _outboxPort.pendingBatch(
      limit: config.syncBatchSize,
      now: batchCutoff,
    );
    if (batchResult case Err<List<OutboxEntry>>(:final failure)) {
      return Err(failure);
    }
    final entries = (batchResult as Success<List<OutboxEntry>>).value;
    if (entries.isEmpty) {
      return const Success(
        SyncResult(
          syncedCount: 0,
          failedCount: 0,
          permanentlyFailedCount: 0,
        ),
      );
    }

    final measurements = entries.map((e) => e.measurement).toList();
    final remoteResult = await _remoteStore.upsertBatch(measurements);

    if (remoteResult case Success<void>()) {
      final markResult = await _outboxPort.markSent(
        entries.map((e) => e.id).toList(),
      );
      if (markResult case Err<void>(:final failure)) {
        return Err(failure);
      }
      return Success(
        SyncResult(
          syncedCount: entries.length,
          failedCount: 0,
          permanentlyFailedCount: 0,
        ),
      );
    }

    final failure = (remoteResult as Err<void>).failure;
    var failedCount = 0;
    var permanentCount = 0;

    for (final entry in entries) {
      final nextAttempt = entry.attemptCount + 1;
      final isPermanent = nextAttempt >= maxAttempts;
      final nextRetryAt = isPermanent
          ? null
          : currentTime.add(computeBackoff(entry.attemptCount));

      final markResult = await _outboxPort.markFailed(
        id: entry.id,
        error: failure.message,
        nextRetryAt: nextRetryAt,
        permanent: isPermanent,
      );
      if (markResult case Err<void>(:final failure)) {
        return Err(failure);
      }

      if (isPermanent) {
        permanentCount++;
      } else {
        failedCount++;
      }
    }

    return Success(
      SyncResult(
        syncedCount: 0,
        failedCount: failedCount,
        permanentlyFailedCount: permanentCount,
      ),
    );
  }

  /// Computes bounded exponential backoff with 0..20% positive jitter.
  Duration computeBackoff(int previousAttempts) {
    final shift = previousAttempts.clamp(0, 10);
    final exponential = baseDelaySeconds * (1 << shift);
    final base = min(maxDelaySeconds, exponential);
    final jitter = (base * 0.2 * _random.nextDouble()).round();
    final seconds = min(maxDelaySeconds, base + jitter);
    return Duration(seconds: seconds);
  }
}
