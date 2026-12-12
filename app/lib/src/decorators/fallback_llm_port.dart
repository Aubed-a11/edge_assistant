/// Seamless cloud-to-local fallback decorator (Increment I5, section 3.5).
library;

import 'dart:async';

import 'package:domain/domain.dart';

/// Wraps a primary cloud [LlmPort] and falls back cleanly to [_fallback].
///
/// Handles both pre-flight failures (offline, HTTP errors, open circuit) and
/// mid-stream socket interruptions without blocking or throwing. Cooperative
/// cancellations (`CancelledFailure`), validation errors, and privacy blocks
/// are propagated directly without triggering fallback.
class FallbackLlmPort implements LlmPort {
  /// Creates a [FallbackLlmPort].
  const new({
    required this._primary,
    required this._fallback,
  });

  final LlmPort _primary;
  final LlmPort _fallback;

  @override
  bool get isLoaded => _primary.isLoaded || _fallback.isLoaded;

  @override
  Future<Result<void>> preload() async {
    await _primary.preload();
    if (_fallback.isLoaded) return const Success(null);
    final res = await _fallback.preload();
    return res;
  }

  @override
  Stream<Result<Token>> generate(
    Prompt prompt,
    GenerationParams params,
    CancelToken cancelToken,
  ) async* {
    if (cancelToken.isCancelled) {
      yield const Err(CancelledFailure());
      return;
    }

    Failure? fallbackTrigger;
    final primaryIterator = StreamIterator<Result<Token>>(
      _primary.generate(prompt, params, cancelToken),
    );
    try {
      while (await primaryIterator.moveNext()) {
        final chunk = primaryIterator.current;
        switch (chunk) {
          case Success<Token>():
            yield chunk;
          case Err<Token>(:final failure):
            if (_isNonFallbackFailure(failure)) {
              yield chunk;
              return;
            }
            fallbackTrigger = failure;
        }
        if (fallbackTrigger != null) break;
      }
    } finally {
      unawaited(primaryIterator.cancel());
    }

    if (fallbackTrigger == null || cancelToken.isCancelled) {
      if (cancelToken.isCancelled) {
        yield const Err(CancelledFailure());
      }
      return;
    }

    if (!_fallback.isLoaded) {
      final preloadRes = await _fallback.preload();
      if (preloadRes case Err<void>(:final failure)) {
        yield Err(failure);
        return;
      }
    }

    var fallbackIndex = 0;
    final fallbackIterator = StreamIterator<Result<Token>>(
      _fallback.generate(prompt, params, cancelToken),
    );
    try {
      while (await fallbackIterator.moveNext()) {
        final chunk = fallbackIterator.current;
        switch (chunk) {
          case Success<Token>(:final value):
            yield Success(
              Token(
                text: value.text,
                index: fallbackIndex++,
                isFinal: value.isFinal,
                elapsedMs: value.elapsedMs,
                provenance: Provenance.fallback,
              ),
            );
          case Err<Token>():
            yield chunk;
            return;
        }
      }
    } finally {
      unawaited(fallbackIterator.cancel());
    }
  }

  bool _isNonFallbackFailure(Failure failure) => switch (failure) {
        CancelledFailure() => true,
        ValidationFailure() => true,
        PrivacyViolationFailure() => true,
        UnsupportedCommandFailure() => false,
        PermissionFailure() => false,
        StorageFailure() => false,
        CircuitOpenFailure() => false,
        NetworkFailure() => false,
        InferenceFailure() => false,
        ModelNotReadyFailure() => false,
        UnexpectedFailure() => false,
      };
}
