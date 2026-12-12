/// Secondary port for recording inference measurements and CSV fallback export.
library;

import 'package:domain/src/common/result.dart';
import 'package:domain/src/entities/measurement.dart';

/// Contract for local measurement persistence.
///
/// Implementations persist both the [Measurement] and its corresponding outbox
/// entry in the same atomic transaction.
abstract interface class MetricsPort {
  /// Persists [measurement] and queues it in the outbox atomically.
  Future<Result<void>> record(Measurement measurement);

  /// Exports all recorded measurements as CSV for offline fallback inspection.
  Future<Result<String>> exportCsv();
}
