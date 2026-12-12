/// Secondary port for transactional outbox synchronization state.
library;

import 'package:domain/src/common/result.dart';
import 'package:domain/src/common/uuid_v7.dart';
import 'package:domain/src/entities/measurement.dart';

/// Contract for managing pending outbox batches before remote sync.
abstract interface class OutboxPort {
  /// Returns up to [limit] pending entries eligible at [now].
  Future<Result<List<OutboxEntry>>> pendingBatch({
    required int limit,
    DateTime? now,
  });

  /// Marks all entries matching [ids] as sent after server confirmation.
  Future<Result<void>> markSent(List<UuidV7> ids);

  /// Records a failed sync attempt for [id] with optional backoff timestamp.
  Future<Result<void>> markFailed({
    required UuidV7 id,
    required String error,
    required DateTime? nextRetryAt,
    required bool permanent,
  });

  /// Returns the current number of pending (unsent) outbox entries.
  Future<Result<int>> pendingCount();
}
