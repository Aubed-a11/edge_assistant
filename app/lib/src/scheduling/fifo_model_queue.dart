/// Single-heavy-model FIFO execution queue preventing CPU/RAM contention.
library;

import 'dart:async';
import 'dart:collection';

import 'package:domain/domain.dart';

/// Exclusive lease granted by [FifoModelQueue] for running one heavy model.
class FifoLease {
  /// Creates a [FifoLease].
  new(this._onRelease);

  final void Function() _onRelease;
  bool _released = false;

  /// Releases this slot so the next queued operation can start.
  void release() {
    if (_released) return;
    _released = true;
    _onRelease();
  }
}

class _QueueWaiter {
  new(this.completer);

  final Completer<FifoLease> completer;
  bool cancelled = false;
  void Function()? unsubscribe;
}

/// Strictly serializes heavy inference/preload operations across local engines
/// so LLM and Vision never compete for CPU cores or RAM (section 3.6.2).
class FifoModelQueue {
  /// Creates an idle [FifoModelQueue].
  new();

  final Queue<_QueueWaiter> _waiters = Queue<_QueueWaiter>();
  bool _busy = false;

  /// Number of callers waiting in the queue right now.
  int get pendingCount => _waiters.length;

  /// Whether an active lease is currently held.
  bool get isBusy => _busy;

  /// Acquires an exclusive FIFO slot, respecting optional [cancelToken].
  Future<Result<FifoLease>> acquire([CancelToken? cancelToken]) async {
    if (cancelToken != null && cancelToken.isCancelled) {
      return const Err(CancelledFailure());
    }

    if (!_busy) {
      _busy = true;
      return Success(FifoLease(_releaseNext));
    }

    final completer = Completer<FifoLease>();
    final waiter = _QueueWaiter(completer);
    _waiters.addLast(waiter);

    if (cancelToken != null) {
      waiter.unsubscribe = cancelToken.onCancel(() {
        if (waiter.cancelled || completer.isCompleted) return;
        waiter.cancelled = true;
        _waiters.remove(waiter);
        completer.completeError(const CancelledFailure());
      });
    }

    try {
      final lease = await completer.future;
      waiter.unsubscribe?.call();
      return Success(lease);
    } on CancelledFailure catch (failure) {
      waiter.unsubscribe?.call();
      return Err(failure);
    }
  }

  void _releaseNext() {
    while (_waiters.isNotEmpty) {
      final next = _waiters.removeFirst();
      if (next.cancelled || next.completer.isCompleted) {
        continue;
      }
      next.unsubscribe?.call();
      next.completer.complete(FifoLease(_releaseNext));
      return;
    }
    _busy = false;
  }
}

/// [LlmPort] decorator executing [preload] and [generate] via [FifoModelQueue].
class QueuedLlmPort implements LlmPort {
  /// Creates a [QueuedLlmPort].
  const new({
    required this._delegate,
    required this._queue,
  });

  final LlmPort _delegate;
  final FifoModelQueue _queue;

  @override
  bool get isLoaded => _delegate.isLoaded;

  @override
  Future<Result<void>> preload() async {
    final leaseRes = await _queue.acquire();
    switch (leaseRes) {
      case Err<FifoLease>(:final failure):
        return Err(failure);
      case Success<FifoLease>(value: final lease):
        try {
          return await _delegate.preload();
        } finally {
          lease.release();
        }
    }
  }

  @override
  Stream<Result<Token>> generate(
    Prompt prompt,
    GenerationParams params,
    CancelToken cancelToken,
  ) {
    final leaseFuture = _queue.acquire(cancelToken);
    return _streamWithLease(leaseFuture, prompt, params, cancelToken);
  }

  Stream<Result<Token>> _streamWithLease(
    Future<Result<FifoLease>> leaseFuture,
    Prompt prompt,
    GenerationParams params,
    CancelToken cancelToken,
  ) async* {
    final leaseRes = await leaseFuture;
    switch (leaseRes) {
      case Err<FifoLease>(:final failure):
        yield Err(failure);
      case Success<FifoLease>(value: final lease):
        try {
          yield* _delegate.generate(prompt, params, cancelToken);
        } finally {
          lease.release();
        }
    }
  }
}

/// [VisionPort] decorator sharing [FifoModelQueue] with [QueuedLlmPort].
class QueuedVisionPort implements VisionPort {
  /// Creates a [QueuedVisionPort].
  const new({
    required this._delegate,
    required this._queue,
  });

  final VisionPort _delegate;
  final FifoModelQueue _queue;

  @override
  bool get isLoaded => _delegate.isLoaded;

  @override
  Future<Result<void>> preload() async {
    final leaseRes = await _queue.acquire();
    switch (leaseRes) {
      case Err<FifoLease>(:final failure):
        return Err(failure);
      case Success<FifoLease>(value: final lease):
        try {
          return await _delegate.preload();
        } finally {
          lease.release();
        }
    }
  }

  @override
  Future<Result<ImageLabel>> classify(ImageBytes image) async {
    final leaseRes = await _queue.acquire();
    switch (leaseRes) {
      case Err<FifoLease>(:final failure):
        return Err(failure);
      case Success<FifoLease>(value: final lease):
        try {
          return await _delegate.classify(image);
        } finally {
          lease.release();
        }
    }
  }
}
