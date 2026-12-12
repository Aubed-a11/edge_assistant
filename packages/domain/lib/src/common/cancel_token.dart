/// Cooperative cancellation signal propagated down to native engines.
library;

import 'dart:async';

/// Token allowing callers to cancel in-flight streaming or engine operations.
class CancelToken {
  /// Creates an active, uncancelled [CancelToken].
  new();

  final Completer<void> _completer = Completer<void>();
  final List<void Function()> _listeners = [];
  bool _isCancelled = false;

  /// Whether [cancel] has been called on this token.
  bool get isCancelled => _isCancelled;

  /// Future that completes as soon as this token is cancelled.
  Future<void> get whenCancelled => _completer.future;

  /// Marks this token as cancelled and notifies registered listeners once.
  void cancel() {
    if (_isCancelled) return;
    _isCancelled = true;
    if (!_completer.isCompleted) {
      _completer.complete();
    }
    final snapshot = List<void Function()>.of(_listeners);
    _listeners.clear();
    for (final listener in snapshot) {
      listener();
    }
  }

  /// Registers a [listener] invoked upon cancellation.
  ///
  /// If this token is already cancelled, [listener] runs immediately and the
  /// returned unsubscribe callback is a no-op.
  void Function() onCancel(void Function() listener) {
    if (_isCancelled) {
      listener();
      return () {};
    }
    _listeners.add(listener);
    return () {
      _listeners.remove(listener);
    };
  }
}
