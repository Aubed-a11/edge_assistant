/// In-memory fake implementation of [LlmPort] with streaming & cancellation.
library;

import 'dart:convert';

import 'package:domain/src/common/cancel_token.dart';
import 'package:domain/src/common/failure.dart';
import 'package:domain/src/common/result.dart';
import 'package:domain/src/entities/prompt.dart';
import 'package:domain/src/entities/token.dart';
import 'package:domain/src/ports/llm_port.dart';

/// Fake [LlmPort] simulating streaming token generation and cancellation.
class FakeLlmPort implements LlmPort {
  /// Creates a [FakeLlmPort].
  new({
    bool loaded = true,
    this.tokens = const ["L'edge ", 'computing ', 'traite ', 'en ', 'local.'],
    this.tokenDelay = Duration.zero,
    this.serverDurationMs,
    this.forcedFailure,
  }) : _isLoaded = loaded;

  /// Token chunks emitted during [generate].
  List<String> tokens;

  /// Delay between emitted tokens.
  Duration tokenDelay;

  /// Optional server duration attached to emitted tokens (cloud simulation).
  int? serverDurationMs;

  /// Optional failure emitted on [preload] or [generate].
  Failure? forcedFailure;

  bool _isLoaded;
  int _callCount = 0;
  int _bytesReceived = 0;
  Prompt? _lastPrompt;
  GenerationParams? _lastParams;

  /// Number of [generate] invocations received by this instance.
  int get callCount => _callCount;

  /// Cumulative UTF-8 prompt bytes received across all [generate] calls.
  int get bytesReceived => _bytesReceived;

  /// Most recent [Prompt] passed to [generate].
  Prompt? get lastPrompt => _lastPrompt;

  /// Most recent [GenerationParams] passed to [generate].
  GenerationParams? get lastParams => _lastParams;

  @override
  bool get isLoaded => _isLoaded;

  @override
  Future<Result<void>> preload() async {
    final failure = forcedFailure;
    if (failure != null) return Err(failure);
    _isLoaded = true;
    return const Success(null);
  }

  @override
  Stream<Result<Token>> generate(
    Prompt prompt,
    GenerationParams params,
    CancelToken cancelToken,
  ) async* {
    _callCount++;
    _lastPrompt = prompt;
    _lastParams = params;
    _bytesReceived +=
        utf8.encode(prompt.systemPrompt).length +
        utf8.encode(prompt.userMessage).length;

    if (cancelToken.isCancelled) {
      yield const Err(CancelledFailure());
      return;
    }

    final failure = forcedFailure;
    if (failure != null) {
      yield Err(failure);
      return;
    }

    if (!_isLoaded) {
      yield const Err(
        ModelNotReadyFailure(message: 'LLM model is not loaded.'),
      );
      return;
    }

    final sw = Stopwatch()..start();
    final limit = params.maxTokens < tokens.length
        ? params.maxTokens
        : tokens.length;

    for (var i = 0; i < limit; i++) {
      if (tokenDelay > Duration.zero) {
        await Future.any<void>([
          Future<void>.delayed(tokenDelay),
          cancelToken.whenCancelled,
        ]);
      }
      if (cancelToken.isCancelled) {
        yield const Err(CancelledFailure());
        return;
      }
      final isLast = i == limit - 1;
      yield Success(
        Token(
          text: tokens[i],
          index: i,
          isFinal: isLast,
          elapsedMs: sw.elapsedMilliseconds,
          serverDurationMs: isLast ? serverDurationMs : null,
        ),
      );
    }
  }
}
