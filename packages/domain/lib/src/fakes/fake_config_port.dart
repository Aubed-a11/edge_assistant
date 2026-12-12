/// In-memory fake implementation of [ConfigPort].
library;

import 'package:domain/src/common/failure.dart';
import 'package:domain/src/common/result.dart';
import 'package:domain/src/entities/config.dart';
import 'package:domain/src/ports/config_port.dart';

/// Fake [ConfigPort] holding an updatable in-memory [Config].
class FakeConfigPort implements ConfigPort {
  /// Creates a [FakeConfigPort].
  new({
    Config initialConfig = const Config(),
    this.forcedFailure,
  }) : config = initialConfig;

  /// Active configuration returned by [current].
  Config config;

  /// Optional failure returned by [current].
  Failure? forcedFailure;

  @override
  Future<Result<Config>> current() async {
    final failure = forcedFailure;
    if (failure != null) return Err(failure);
    return Success(config);
  }
}
