import 'package:adapters/adapters.dart';
import 'package:domain/contract_tests.dart';
import 'package:domain/domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeTtsEngine implements TtsEngine {
  final List<String> spoken = [];
  String? configuredLanguage;
  double? configuredRate;
  double? configuredPitch;
  bool? awaitedCompletion;
  int stopCalls = 0;
  Object? forcedError;

  void _throwIfForced() {
    final err = forcedError;
    if (err case final Exception exception) throw exception;
    if (err case final Error error) throw error;
  }

  @override
  Future<void> setLanguage(String language) async {
    _throwIfForced();
    configuredLanguage = language;
  }

  @override
  Future<void> setSpeechRate(double rate) async {
    configuredRate = rate;
  }

  @override
  Future<void> setPitch(double pitch) async {
    configuredPitch = pitch;
  }

  @override
  Future<void> awaitSpeakCompletion(bool awaitCompletion) async {
    awaitedCompletion = awaitCompletion;
  }

  @override
  Future<void> speak(String text) async {
    _throwIfForced();
    spoken.add(text);
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    _throwIfForced();
  }
}

void main() {
  runTextToSpeechPortContractTests(
    group: group,
    test: test,
    createPort: () async => FlutterTtsAdapter(engine: _FakeTtsEngine()),
    createFailingPort: () async => FlutterTtsAdapter(
      engine: _FakeTtsEngine()
        ..forcedError = PlatformException(
          code: 'TTS_UNAVAILABLE',
          message: 'Synthèse vocale indisponible',
        ),
    ),
  );

  group('FlutterTtsAdapter details', () {
    test('lazily configures fr-FR once and skips whitespace sentences',
        () async {
      final engine = _FakeTtsEngine();
      final adapter = FlutterTtsAdapter(engine: engine);

      expect(await adapter.speak('   '), equals(const Success<void>(null)));
      expect(engine.configuredLanguage, isNull);

      expect(
        await adapter.speak('Première phrase.'),
        equals(const Success<void>(null)),
      );
      expect(engine.configuredLanguage, equals('fr-FR'));
      expect(engine.configuredRate, equals(0.5));
      expect(engine.configuredPitch, equals(1.0));
      expect(engine.awaitedCompletion, isTrue);

      await adapter.speak('Deuxième phrase.');
      expect(
        engine.spoken,
        equals(['Première phrase.', 'Deuxième phrase.']),
      );
    });

    test('maps unexpected exceptions from speak and stop to InferenceFailure',
        () async {
      final engine = _FakeTtsEngine()..forcedError = StateError('Native crash');
      final adapter = FlutterTtsAdapter(engine: engine);

      expect(
        (await adapter.speak('Bonjour.')).failureOrNull,
        isA<InferenceFailure>(),
      );
      expect(
        (await adapter.stop()).failureOrNull,
        isA<InferenceFailure>(),
      );
    });

    test('degrades to non-blocking mode after first completion timeout',
        () async {
      final engine = _HangingWhenAwaitingTtsEngine();
      final adapter = FlutterTtsAdapter(
        engine: engine,
        speakTimeout: const Duration(milliseconds: 20),
      );

      final first = await adapter.speak('Phrase bloquée.');
      expect(first.failureOrNull, isA<InferenceFailure>());
      expect(adapter.isCompletionDegraded, isTrue);

      // Wait briefly for the async degradation microtask to disable completion.
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(engine.awaitedCompletion, isFalse);

      final second = await adapter.speak('Phrase suivante fluide.');
      expect(second.isSuccess, isTrue);
      expect(engine.spoken, contains('Phrase suivante fluide.'));
    });
  });
}

class _HangingWhenAwaitingTtsEngine extends _FakeTtsEngine {
  @override
  Future<void> speak(String text) {
    if (awaitedCompletion ?? true) {
      return Future<void>.delayed(const Duration(seconds: 5));
    }
    spoken.add(text);
    return Future<void>.value();
  }
}
