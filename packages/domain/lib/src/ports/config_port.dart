/// Secondary port for reading dynamic application and engine configuration.
library;

import 'package:domain/src/common/result.dart';
import 'package:domain/src/entities/config.dart';

/// Contract providing dynamic thresholds, thread counts, and active mode.
abstract interface class ConfigPort {
  /// Returns the active [Config].
  Future<Result<Config>> current();
}
