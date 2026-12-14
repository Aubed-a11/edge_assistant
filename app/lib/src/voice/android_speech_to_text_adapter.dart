/// Native Android `SpeechRecognizer` adapter implementing [SpeechToTextPort].
library;

import 'dart:async';
import 'dart:collection';

import 'package:domain/domain.dart';
import 'package:flutter/services.dart';

class _AndroidSttSession {
  final Queue<Result<Transcript>> _pending = Queue<Result<Transcript>>();
  Completer<void>? _wake;
  bool _closed = false;

  bool get isClosed => _closed;
  bool get hasPending => _pending.isNotEmpty;

  Result<Transcript> takeNext() => _pending.removeFirst();

  void push(Result<Transcript> item) {
    if (_closed) return;
    _pending.addLast(item);
    _signal();
  }

  void finish() {
    if (_closed) return;
    _closed = true;
    _signal();
  }

  Future<void> waitForEvent() {
    if (_closed || _pending.isNotEmpty) {
      return Future<void>.syncValue(null);
    }
    final completer = _wake ??= Completer<void>();
    return completer.future;
  }

  void _signal() {
    final wake = _wake;
    if (wake != null && !wake.isCompleted) {
      _wake = null;
      wake.complete();
    }
  }
}

/// Captures spoken utterances using Android's system `SpeechRecognizer`
/// via `AndroidSpeechRecognizerBridge`.
class AndroidSpeechToTextAdapter implements SpeechToTextPort {
  /// Creates an [AndroidSpeechToTextAdapter].
  new({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
    this.locale = 'fr-FR',
    this.preferOffline = true,
  }) : _methodChannel = methodChannel ?? _defaultMethodChannel,
       _eventChannel = eventChannel ?? _defaultEventChannel;

  static const MethodChannel _defaultMethodChannel = MethodChannel(
    'com.edgeassistant.edge_assistant/android_stt/methods',
  );
  static const EventChannel _defaultEventChannel = EventChannel(
    'com.edgeassistant.edge_assistant/android_stt/events',
  );

  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;

  /// BCP-47 speech locale requested from Android's recognizer.
  final String locale;

  /// Whether Android should prefer an offline voice model when installed.
  final bool preferOffline;

  Stream<Object?>? _sharedEvents;
  _AndroidSttSession? _activeSession;
  StreamSubscription<Object?>? _activeSub;

  Stream<Object?> get _rawStream =>
      _sharedEvents ??= _eventChannel.receiveBroadcastStream();

  @override
  Stream<Result<Transcript>> listen() async* {
    if (_activeSession != null || _activeSub != null) {
      await _closeActiveSession(stopNative: true);
    }

    final session = _AndroidSttSession();
    _activeSession = session;

    final sub = _rawStream.listen(
      (event) {
        if (session.isClosed || !identical(_activeSession, session)) {
          return;
        }
        if (event is! Map<Object?, Object?>) return;
        final text = (event['text'] as String? ?? '').trim();
        final isFinal = event['isFinal'] == true;
        final rawConf = event['confidence'];
        final confidence =
            rawConf is num ? rawConf.toDouble().clamp(0.0, 1.0) : 0.9;
        if (!isFinal && text.isEmpty) {
          return;
        }
        session.push(
          Success(
            Transcript(
              text: text,
              isFinal: isFinal,
              confidence: confidence,
            ),
          ),
        );
        if (isFinal) {
          session.finish();
        }
      },
      onError: (Object error, StackTrace _) {
        if (session.isClosed || !identical(_activeSession, session)) {
          return;
        }
        final failure = error is PlatformException
            ? _mapPlatformException(error)
            : InferenceFailure(
                message: 'Erreur reconnaissance vocale Android.',
                cause: error,
              );
        session
          ..push(Err(failure))
          ..finish();
      },
      onDone: session.finish,
    );
    _activeSub = sub;

    try {
      try {
        await _methodChannel.invokeMethod<void>('startListening', {
          'locale': locale,
          'preferOffline': preferOffline,
        });
      } on PlatformException catch (error) {
        session
          ..push(Err(_mapPlatformException(error)))
          ..finish();
      } on Object catch (error) {
        session
          ..push(
            Err(
              InferenceFailure(
                message: "Impossible de démarrer l'écoute vocale Android.",
                cause: error,
              ),
            ),
          )
          ..finish();
      }

      while (true) {
        while (session.hasPending) {
          yield session.takeNext();
        }
        if (session.isClosed) {
          break;
        }
        await session.waitForEvent();
      }
    } finally {
      if (identical(_activeSession, session)) {
        _activeSession = null;
      }
      session.finish();
      if (identical(_activeSub, sub)) {
        _activeSub = null;
      }
      unawaited(sub.cancel());
    }
  }

  @override
  Future<Result<void>> stop() async {
    try {
      await _closeActiveSession(stopNative: true);
      return const Success(null);
    } on PlatformException catch (error) {
      return Err(_mapPlatformException(error));
    } on Object catch (error) {
      return Err(
        InferenceFailure(
          message: "Impossible d'arrêter l'écoute vocale Android.",
          cause: error,
        ),
      );
    }
  }

  Future<void> _closeActiveSession({required bool stopNative}) async {
    final session = _activeSession;
    _activeSession = null;
    session?.finish();

    final sub = _activeSub;
    _activeSub = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }

    if (stopNative) {
      try {
        await _methodChannel.invokeMethod<void>('stopListening');
      } on MissingPluginException {
        // Ignore in headless unit tests.
      }
    }
  }

  Failure _mapPlatformException(PlatformException error) {
    final msg = error.message ?? error.code;
    return switch (error.code) {
      'PERMISSION_DENIED' => PermissionFailure(message: msg, cause: error),
      'STT_UNAVAILABLE' => ModelNotReadyFailure(message: msg, cause: error),
      _ => InferenceFailure(message: msg, cause: error),
    };
  }
}
