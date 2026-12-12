/// Secondary port for response caching.
library;

import 'package:domain/src/common/result.dart';

/// Contract for local key-value response caching.
abstract interface class CachePort {
  /// Reads the cached response associated with [key], or `null` if absent.
  Future<Result<String?>> read(String key);

  /// Stores [value] under [key].
  Future<Result<void>> write(String key, String value);

  /// Removes a single cache entry identified by [key].
  Future<Result<void>> invalidate(String key);

  /// Clears all cached entries.
  Future<Result<void>> clear();
}
