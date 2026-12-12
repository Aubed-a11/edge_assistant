/// Secondary port for idempotent remote measurement storage (Supabase).
library;

import 'package:domain/src/common/result.dart';
import 'package:domain/src/entities/measurement.dart';

/// Contract for uploading measurement batches to the remote store.
abstract interface class RemoteMeasurementStorePort {
  /// Upserts [measurements] idempotently keyed on each measurement's UUIDv7.
  Future<Result<void>> upsertBatch(List<Measurement> measurements);
}
