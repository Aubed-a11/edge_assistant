/// In-memory fake implementation of [OutboxPort].
library;

import 'package:domain/src/common/failure.dart';
import 'package:domain/src/common/result.dart';
import 'package:domain/src/common/uuid_v7.dart';
import 'package:domain/src/entities/measurement.dart';
import 'package:domain/src/ports/outbox_port.dart';

/// Fake [OutboxPort] managing pending, retried, and sent outbox entries.
class FakeOutboxPort implements OutboxPort {
  /// Creates a [FakeOutboxPort] optionally pre-populated with [initial].
  new({
    List<Measurement> initial = const [],
    this.forcedFailure,
  }) {
    initial.forEach(enqueue);
  }

  final Map<UuidV7, OutboxEntry> _entries = {};

  /// Optional failure returned by outbox operations.
  Failure? forcedFailure;

  /// Read-only view of all outbox entries keyed by measurement UUIDv7.
  Map<UuidV7, OutboxEntry> get entries =>
      Map<UuidV7, OutboxEntry>.unmodifiable(_entries);

  /// Enqueues [measurement] as a pending [OutboxEntry].
  void enqueue(Measurement measurement, {DateTime? createdAt}) {
    _entries[measurement.id] = OutboxEntry(
      id: measurement.id,
      measurement: measurement,
      createdAt: (createdAt ?? measurement.id.timestamp).toUtc(),
    );
  }

  @override
  Future<Result<List<OutboxEntry>>> pendingBatch({
    required int limit,
    DateTime? now,
  }) async {
    final failure = forcedFailure;
    if (failure != null) return Err(failure);
    if (limit <= 0) {
      return const Err(
        ValidationFailure(message: 'Batch limit must be positive.'),
      );
    }

    final referenceTime = (now ?? DateTime.now().toUtc()).toUtc();
    final eligible = _entries.values.where((entry) {
      if (entry.status != OutboxStatus.pending) return false;
      final retryAt = entry.nextRetryAt;
      if (retryAt == null) return true;
      return !retryAt.isAfter(referenceTime);
    }).toList()
      ..sort((a, b) => a.id.compareTo(b.id));

    return Success(eligible.take(limit).toList());
  }

  @override
  Future<Result<void>> markSent(List<UuidV7> ids) async {
    final failure = forcedFailure;
    if (failure != null) return Err(failure);

    for (final id in ids) {
      final current = _entries[id];
      if (current != null) {
        _entries[id] = current.copyWith(status: OutboxStatus.sent);
      }
    }
    return const Success(null);
  }

  @override
  Future<Result<void>> markFailed({
    required UuidV7 id,
    required String error,
    required DateTime? nextRetryAt,
    required bool permanent,
  }) async {
    final failure = forcedFailure;
    if (failure != null) return Err(failure);

    final current = _entries[id];
    if (current != null) {
      _entries[id] = current.copyWith(
        attemptCount: current.attemptCount + 1,
        lastError: error,
        nextRetryAt: nextRetryAt,
        status:
            permanent ? OutboxStatus.failedPermanent : OutboxStatus.pending,
      );
    }
    return const Success(null);
  }

  @override
  Future<Result<int>> pendingCount() async {
    final failure = forcedFailure;
    if (failure != null) return Err(failure);

    final count = _entries.values
        .where((entry) => entry.status == OutboxStatus.pending)
        .length;
    return Success(count);
  }
}
