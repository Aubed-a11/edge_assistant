/// In-memory fake implementation of [RemoteMeasurementStorePort].
library;

import 'package:domain/src/common/failure.dart';
import 'package:domain/src/common/result.dart';
import 'package:domain/src/entities/measurement.dart';
import 'package:domain/src/ports/remote_measurement_store_port.dart';

/// Fake [RemoteMeasurementStorePort] enforcing idempotent UUIDv7 upserts.
class FakeRemoteMeasurementStorePort implements RemoteMeasurementStorePort {
  /// Creates a [FakeRemoteMeasurementStorePort].
  new({
    this.forcedFailure,
    this.failNextBatch = false,
  });

  final Map<String, Measurement> _storedById = {};

  /// Persistent failure returned on every [upsertBatch] call when non-null.
  Failure? forcedFailure;

  /// One-shot flag simulating a transient network failure on the next call.
  bool failNextBatch;

  int _upsertCallCount = 0;

  /// Number of [upsertBatch] calls made against this remote store.
  int get upsertCallCount => _upsertCallCount;

  /// Deduplicated measurements stored remotely, keyed by UUIDv7 string.
  Map<String, Measurement> get storedById =>
      Map<String, Measurement>.unmodifiable(_storedById);

  @override
  Future<Result<void>> upsertBatch(List<Measurement> measurements) async {
    _upsertCallCount++;
    if (failNextBatch) {
      failNextBatch = false;
      return const Err(
        NetworkFailure(message: 'Simulated transient network interruption.'),
      );
    }

    final failure = forcedFailure;
    if (failure != null) return Err(failure);

    for (final measurement in measurements) {
      _storedById[measurement.id.value] = measurement;
    }
    return const Success(null);
  }
}
