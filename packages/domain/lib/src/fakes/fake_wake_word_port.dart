/// In-memory fake implementation of [WakeWordPort].
library;

import 'dart:async';

import 'package:domain/src/common/failure.dart';
import 'package:domain/src/common/result.dart';
import 'package:domain/src/entities/transcript.dart';
import 'package:domain/src/ports/wake_word_port.dart';

/// Fake [WakeWordPort] allowing tests to emit synthetic [WakeEvent]s.
class FakeWakeWordPort implements WakeWordPort {
  /// Creates a [FakeWakeWordPort].
  new({this.forcedFailure});

  final StreamController<Result<WakeEvent>> _controller =
      StreamController<Result<WakeEvent>>.broadcast();

  /// Optional failure returned on [start] or [stop].
  Failure? forcedFailure;

  bool _isListening = false;

  /// Whether [start] has been called and not yet stopped.
  bool get isListening => _isListening;

  @override
  Stream<Result<WakeEvent>> events() => _controller.stream;

  @override
  Future<Result<void>> start() async {
    final failure = forcedFailure;
    if (failure != null) return Err(failure);
    _isListening = true;
    return const Success(null);
  }

  @override
  Future<Result<void>> stop() async {
    final failure = forcedFailure;
    if (failure != null) return Err(failure);
    _isListening = false;
    return const Success(null);
  }

  /// Pushes a synthetic [event] onto [events].
  void emit(WakeEvent event) {
    if (!_controller.isClosed) {
      _controller.add(Success(event));
    }
  }

  /// Pushes a synthetic [failure] onto [events].
  void emitFailure(Failure failure) {
    if (!_controller.isClosed) {
      _controller.add(Err(failure));
    }
  }

  /// Closes the underlying stream controller.
  Future<void> dispose() => _controller.close();
}
