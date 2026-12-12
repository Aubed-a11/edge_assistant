/// Typed failure hierarchy for domain ports and application use cases.
library;

import 'package:meta/meta.dart';

/// Base sealed class for all typed failures crossing domain boundaries.
///
/// Exceptions must never cross port boundaries; adapters map failures into
/// one of these concrete subtypes.
@immutable
sealed class Failure {
  /// Creates a [Failure] with a human-readable [message] and optional [cause].
  const new({
    required this.message,
    this.cause,
  });

  /// Human-readable description of what failed.
  final String message;

  /// Optional underlying cause retained for diagnostics.
  final Object? cause;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other.runtimeType == runtimeType &&
          other is Failure &&
          other.message == message &&
          other.cause == cause);

  @override
  int get hashCode => Object.hash(runtimeType, message, cause);

  @override
  String toString() {
    final name = switch (this) {
      CancelledFailure() => 'CancelledFailure',
      NetworkFailure() => 'NetworkFailure',
      ModelNotReadyFailure() => 'ModelNotReadyFailure',
      InferenceFailure() => 'InferenceFailure',
      UnsupportedCommandFailure() => 'UnsupportedCommandFailure',
      PermissionFailure() => 'PermissionFailure',
      StorageFailure() => 'StorageFailure',
      CircuitOpenFailure() => 'CircuitOpenFailure',
      PrivacyViolationFailure() => 'PrivacyViolationFailure',
      ValidationFailure() => 'ValidationFailure',
      UnexpectedFailure() => 'UnexpectedFailure',
    };
    return cause == null ? '$name($message)' : '$name($message: $cause)';
  }
}

/// Failure emitted when an operation is cancelled via a cancel token.
final class CancelledFailure extends Failure {
  /// Creates a [CancelledFailure].
  const new({
    super.message = 'Operation cancelled.',
    super.cause,
  });
}

/// Failure emitted when network connectivity or transport fails.
final class NetworkFailure extends Failure {
  /// Creates a [NetworkFailure].
  const new({
    required super.message,
    super.cause,
  });
}

/// Failure emitted when a local model is still loading or unavailable.
final class ModelNotReadyFailure extends Failure {
  /// Creates a [ModelNotReadyFailure].
  const new({
    required super.message,
    super.cause,
  });
}

/// Failure emitted when model inference (LLM, STT, TTS, Vision) fails.
final class InferenceFailure extends Failure {
  /// Creates an [InferenceFailure].
  const new({
    required super.message,
    super.cause,
  });
}

/// Failure emitted when a spoken command is unknown or not allowlisted.
final class UnsupportedCommandFailure extends Failure {
  /// Creates an [UnsupportedCommandFailure].
  const new({
    required super.message,
    super.cause,
  });
}

/// Failure emitted when a required device permission is denied or missing.
final class PermissionFailure extends Failure {
  /// Creates a [PermissionFailure].
  const new({
    required super.message,
    super.cause,
  });
}

/// Failure emitted when local storage (cache, metrics, outbox) fails.
final class StorageFailure extends Failure {
  /// Creates a [StorageFailure].
  const new({
    required super.message,
    super.cause,
  });
}

/// Failure emitted when the cloud circuit breaker is open.
final class CircuitOpenFailure extends Failure {
  /// Creates a [CircuitOpenFailure].
  const new({
    super.message = 'Cloud circuit breaker is open.',
    super.cause,
  });
}

/// Failure emitted when a privacy rule blocks an operation.
final class PrivacyViolationFailure extends Failure {
  /// Creates a [PrivacyViolationFailure].
  const new({
    required super.message,
    super.cause,
  });
}

/// Failure emitted when input arguments fail domain validation.
final class ValidationFailure extends Failure {
  /// Creates a [ValidationFailure].
  const new({
    required super.message,
    super.cause,
  });
}

/// Fallback failure for unexpected uncategorized errors.
final class UnexpectedFailure extends Failure {
  /// Creates an [UnexpectedFailure].
  const new({
    required super.message,
    super.cause,
  });
}
