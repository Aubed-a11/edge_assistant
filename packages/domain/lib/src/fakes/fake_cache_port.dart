/// In-memory fake implementation of [CachePort].
library;

import 'package:domain/src/common/failure.dart';
import 'package:domain/src/common/result.dart';
import 'package:domain/src/ports/cache_port.dart';

/// Fake [CachePort] backed by an in-memory map.
class FakeCachePort implements CachePort {
  /// Creates a [FakeCachePort].
  new({this.forcedFailure});

  final Map<String, String> _entries = {};

  /// Optional failure returned by all cache operations.
  Failure? forcedFailure;

  /// Read-only view of currently cached entries.
  Map<String, String> get entries => Map<String, String>.unmodifiable(_entries);

  @override
  Future<Result<String?>> read(String key) async {
    final failure = forcedFailure;
    if (failure != null) return Err(failure);
    return Success(_entries[key]);
  }

  @override
  Future<Result<void>> write(String key, String value) async {
    final failure = forcedFailure;
    if (failure != null) return Err(failure);
    _entries[key] = value;
    return const Success(null);
  }

  @override
  Future<Result<void>> invalidate(String key) async {
    final failure = forcedFailure;
    if (failure != null) return Err(failure);
    _entries.remove(key);
    return const Success(null);
  }

  @override
  Future<Result<void>> clear() async {
    final failure = forcedFailure;
    if (failure != null) return Err(failure);
    _entries.clear();
    return const Success(null);
  }
}
