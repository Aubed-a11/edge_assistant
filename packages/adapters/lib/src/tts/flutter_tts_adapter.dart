/// Native Android sentence-by-sentence TTS adapter (`TextToSpeechPort`).
library;

import 'dart:async';

import 'package:domain/domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Abstraction over `FlutterTts` for deterministic unit testing.
abstract interface class TtsEngine {
  /// Sets BCP-47 speech synthesis language (e.g. `fr-FR`).
  Future<void> setLanguage(String language);

  /// Sets synthesis speech rate in `[0.0, 1.0]`.
  Future<void> setSpeechRate(double rate);

  /// Sets synthesis pitch multiplier.
  Future<void> setPitch(double pitch);

  /// Enables/disables waiting until utterance playback completes.
  Future<void> awaitSpeakCompletion(bool awaitCompletion);

  /// Synthesizes [text] aloud.
  Future<void> speak(String text);

  /// Halts active speech synthesis immediately.
  Future<void> stop();
}

/// Production [TtsEngine] backed by `package:flutter_tts`.
class DefaultFlutterTtsEngine implements TtsEngine {
  /// Creates a [DefaultFlutterTtsEngine].
  new({FlutterTts? tts}) : _tts = tts ?? FlutterTts();

  final FlutterTts _tts;

  @override
  Future<void> setLanguage(String language) => _tts.setLanguage(language);

  @override
  Future<void> setSpeechRate(double rate) => _tts.setSpeechRate(rate);

  @override
  Future<void> setPitch(double pitch) => _tts.setPitch(pitch);

  @override
  Future<void> awaitSpeakCompletion(bool awaitCompletion) =>
      _tts.awaitSpeakCompletion(awaitCompletion);

  @override
  Future<void> speak(String text) => _tts.speak(text);

  @override
  Future<void> stop() => _tts.stop();
}

/// Native French speech synthesis adapter implementing [TextToSpeechPort].
class FlutterTtsAdapter implements TextToSpeechPort {
  /// Creates a [FlutterTtsAdapter].
  new({
    TtsEngine? engine,
    this.language = 'fr-FR',
    this.speechRate = 0.5,
    this.pitch = 1.0,
    this.configTimeout = const Duration(seconds: 5),
    this.speakTimeout = const Duration(seconds: 8),
  }) : _engine = engine ?? DefaultFlutterTtsEngine();

  final TtsEngine _engine;

  /// BCP-47 synthesis locale (defaults to French `fr-FR`).
  final String language;

  /// Playback speed passed to native TTS.
  final double speechRate;

  /// Pitch multiplier passed to native TTS.
  final double pitch;

  /// Bounded timeout waiting for native TTS initialization calls.
  final Duration configTimeout;

  /// Bounded timeout waiting for a single spoken sentence to complete.
  final Duration speakTimeout;

  bool _configured = false;
  bool _awaitCompletion = true;

  /// Whether native TTS completion callbacks timed out and the adapter
  /// switched to non-blocking playback to avoid stalling the voice pipeline.
  bool get isCompletionDegraded => !_awaitCompletion;

  Future<void> _ensureConfigured() async {
    if (_configured) return;
    await _engine.setLanguage(language).timeout(configTimeout);
    await _engine.setSpeechRate(speechRate).timeout(configTimeout);
    await _engine.setPitch(pitch).timeout(configTimeout);
    await _engine.awaitSpeakCompletion(_awaitCompletion).timeout(configTimeout);
    _configured = true;
  }

  Future<void> _degradeToNonBlocking() async {
    try {
      await _engine.awaitSpeakCompletion(false).timeout(configTimeout);
    } on Object {
      // Best-effort degradation only.
    }
    await stop();
  }

  @override
  Future<Result<void>> speak(String sentence) async {
    final trimmed = sentence.trim();
    if (trimmed.isEmpty) {
      return const Success(null);
    }
    try {
      await _ensureConfigured();
      await _engine.speak(trimmed).timeout(speakTimeout);
      return const Success(null);
    } on TimeoutException catch (error) {
      if (_awaitCompletion) {
        _awaitCompletion = false;
        unawaited(_degradeToNonBlocking());
      } else {
        unawaited(stop());
      }
      return Err(
        InferenceFailure(
          message: 'Délai synthèse vocale dépassé.',
          cause: error,
        ),
      );
    } on PlatformException catch (error) {
      return Err(
        InferenceFailure(
          message: error.message ?? 'Erreur synthèse vocale (${error.code}).',
          cause: error,
        ),
      );
    } on Object catch (error) {
      return Err(
        InferenceFailure(
          message: 'Erreur de synthèse vocale.',
          cause: error,
        ),
      );
    }
  }

  @override
  Future<Result<void>> stop() async {
    try {
      await _engine.stop().timeout(configTimeout);
      return const Success(null);
    } on PlatformException catch (error) {
      return Err(
        InferenceFailure(
          message:
              error.message ?? "Impossible d'arrêter la voix (${error.code}).",
          cause: error,
        ),
      );
    } on Object catch (error) {
      return Err(
        InferenceFailure(
          message: "Impossible d'arrêter la synthèse vocale.",
          cause: error,
        ),
      );
    }
  }
}
