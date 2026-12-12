/// Zero-dependency helpers for running Liskov contract test suites.
///
/// Designed in pure Dart so every workspace package (including user-owned
/// `engine_tflite`) can import `package:domain/contract_tests.dart` under either
/// `package:test` or `package:flutter_test`.
library;

import 'package:domain/src/common/failure.dart';
import 'package:domain/src/common/result.dart';

/// Test group registration callback (compatible with `test` & `flutter_test`).
typedef ContractGroupFn = void Function(
  String description,
  void Function() body,
);

/// Async test registration callback (compatible with `test` & `flutter_test`).
typedef ContractTestFn = void Function(
  String description,
  Future<void> Function() body,
);

/// Asserts that [condition] holds, failing with [reason] otherwise.
void contractExpect(bool condition, String reason) {
  if (!condition) {
    throw AssertionError(reason);
  }
}

/// Asserts that [actual] equals [expected].
void contractExpectEquals<T>(T actual, T expected, String label) {
  if (actual != expected) {
    throw AssertionError(
      'Contract violation for $label: expected <$expected>, got <$actual>.',
    );
  }
}

/// Asserts that [actual] falls within `[min, max]` inclusive.
void contractExpectInRange(
  num actual,
  num min,
  num max,
  String label,
) {
  if (actual < min || actual > max) {
    throw AssertionError(
      'Contract violation for $label: expected value in [$min, $max], '
      'got <$actual>.',
    );
  }
}

/// Asserts that [result] is [Success] and returns its unwrapped value.
T contractExpectSuccess<T>(Result<T> result, String context) {
  return switch (result) {
    Success<T>(:final value) => value,
    Err<T>(:final failure) => throw AssertionError(
      'Expected Success during $context, got Err($failure).',
    ),
  };
}

/// Asserts that [result] is [Err] with a failure of subtype [F].
F contractExpectFailure<T, F extends Failure>(
  Result<T> result,
  String context,
) {
  return switch (result) {
    Success<T>(:final value) => throw AssertionError(
      'Expected Err<$F> during $context, got Success($value).',
    ),
    Err<T>(:final failure) when failure is F => failure,
    Err<T>(:final failure) => throw AssertionError(
      'Expected Err<$F> during $context, got Err(${failure.runtimeType}: '
      '$failure).',
    ),
  };
}
