/// Typed result container replacing thrown exceptions across ports.
library;

import 'package:domain/src/common/failure.dart';
import 'package:meta/meta.dart';

/// Outcome of an operation that can either succeed with [T] or fail cleanly.
@immutable
sealed class Result<T> {
  /// Creates a [Result].
  const new();

  /// Whether this result represents a success.
  bool get isSuccess => this is Success<T>;

  /// Whether this result represents a failure.
  bool get isFailure => this is Err<T>;

  /// Returns the success value or `null` if this is an [Err].
  T? get valueOrNull => switch (this) {
        Success<T>(:final value) => value,
        Err<T>() => null,
      };

  /// Returns the failure or `null` if this is a [Success].
  Failure? get failureOrNull => switch (this) {
        Success<T>() => null,
        Err<T>(:final failure) => failure,
      };

  /// Transforms either branch into [R].
  R fold<R>({
    required R Function(T value) onSuccess,
    required R Function(Failure failure) onFailure,
  }) =>
      switch (this) {
        Success<T>(:final value) => onSuccess(value),
        Err<T>(:final failure) => onFailure(failure),
      };
}

/// Successful [Result] holding a [value] of type [T].
final class Success<T> extends Result<T> {
  /// Creates a [Success] wrapping [value].
  const new(this.value);

  /// The successful value.
  final T value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Success<T> && other.value == value);

  @override
  int get hashCode => Object.hash(Success, value);

  @override
  String toString() => 'Success($value)';
}

/// Failed [Result] holding a typed [failure].
final class Err<T> extends Result<T> {
  /// Creates an [Err] wrapping [failure].
  const new(this.failure);

  /// The typed failure explaining why the operation failed.
  final Failure failure;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Err<T> && other.failure == failure);

  @override
  int get hashCode => Object.hash(Err, failure);

  @override
  String toString() => 'Err($failure)';
}
