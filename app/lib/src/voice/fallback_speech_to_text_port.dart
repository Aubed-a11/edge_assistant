/// Composite [SpeechToTextPort] falling back when offline Vosk model is absent.
library;

import 'dart:async';

import 'package:domain/domain.dart';

/// Delegates speech recognition to [primary] (Vosk) and transparently
/// falls back to [fallback] (Android `SpeechRecognizer`) when the primary
/// engine emits [ModelNotReadyFailure] on start.
class FallbackSpeechToTextPort implements SpeechToTextPort {
  /// Creates a [FallbackSpeechToTextPort].
  new({
    required this.primary,
    required this.fallback,
  });

  /// Primary offline STT port (typically `VoskSpeechToTextAdapter`).
  final SpeechToTextPort primary;

  /// Secondary platform STT port used when Vosk files are not installed.
  final SpeechToTextPort fallback;

  SpeechToTextPort? _activeDelegate;

  @override
  Stream<Result<Transcript>> listen() async* {
    _activeDelegate = primary;
    final primaryIterator = StreamIterator<Result<Transcript>>(
      primary.listen(),
    );
    var closedPrimary = false;
    try {
      final hasFirst = await primaryIterator.moveNext();
      if (!hasFirst) {
        return;
      }

      final firstEvent = primaryIterator.current;
      if (firstEvent case Err<Transcript>(:final failure)
          when failure is ModelNotReadyFailure) {
        closedPrimary = true;
        await primaryIterator.cancel();
        await primary.stop();

        _activeDelegate = fallback;
        yield* fallback.listen();
        return;
      }

      yield firstEvent;
      while (await primaryIterator.moveNext()) {
        yield primaryIterator.current;
      }
    } finally {
      if (!closedPrimary) {
        unawaited(primaryIterator.cancel());
      }
      _activeDelegate = null;
    }
  }

  @override
  Future<Result<void>> stop() async {
    final active = _activeDelegate;
    _activeDelegate = null;
    if (active != null) {
      return await active.stop();
    }
    final resPrimary = await primary.stop();
    await fallback.stop();
    return resPrimary;
  }
}
