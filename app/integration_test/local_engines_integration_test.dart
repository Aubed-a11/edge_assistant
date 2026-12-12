import 'dart:io';

import 'package:adapters/adapters.dart';
import 'package:domain/domain.dart';
import 'package:engine_llamacpp/engine_llamacpp.dart';
import 'package:engine_vosk/engine_vosk.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// On-device integration verification for I3 (target: Tecno Spark 10).
///
/// Run on a connected Android device with:
/// `flutter test integration_test/local_engines_integration_test.dart`
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'DeviceState, HardwareProfile, IntentClassifier & TTS run natively',
      (tester) async {
    final deviceStateAdapter = AndroidDeviceStateAdapter();
    final stateResult = await deviceStateAdapter.current();
    expect(
      stateResult.isSuccess,
      isTrue,
      reason: '${stateResult.failureOrNull}',
    );

    final state = stateResult.valueOrNull!;
    expect(state.freeRamMb, greaterThan(0));

    final config = HardwareProfileSelector.select(
      freeRamMb: state.freeRamMb,
      processorCount: Platform.numberOfProcessors,
    );
    expect(config.llmThreads, inInclusiveRange(2, 4));

    const classifier = RuleBasedIntentClassifierAdapter();
    final sw = Stopwatch()..start();
    final intentRes = await classifier.classify('Ouvre WhatsApp');
    sw.stop();
    expect(intentRes.valueOrNull?.command?.type, equals(CommandType.openApp));
    expect(sw.elapsedMilliseconds, lessThan(200));

    final tts = FlutterTtsAdapter();
    final speakRes = await tts.speak('Test local terminé.');
    expect(speakRes.isSuccess, isTrue, reason: '${speakRes.failureOrNull}');
    expect((await tts.stop()).isSuccess, isTrue);
  });

  testWidgets('LlamaCppLlmAdapter preloads, generates & cancels on-device',
      (tester) async {
    final modelPath = await FllamaCppBackend.resolveDefaultModelPath();
    final exists = File(modelPath).existsSync();
    if (!exists) {
      debugPrint(
        '[QA I3] GGUF absent à $modelPath — saut du test natif llama.cpp '
        '(pousser model.gguf via adb sur app files).',
      );
      return;
    }

    final deviceState = await AndroidDeviceStateAdapter().current();
    final config = HardwareProfileSelector.select(
      freeRamMb: deviceState.valueOrNull?.freeRamMb ?? 4096,
      processorCount: Platform.numberOfProcessors,
    );

    final llm = LlamaCppLlmAdapter(
      modelPathResolver: () async => modelPath,
      preloadParamsResolver: () async => GenerationParamsSnapshot(
        threads: config.llmThreads,
        contextSize: config.llmContextSize,
        numGpuLayers: config.llmNumGpuLayers,
      ),
    );

    final coldSw = Stopwatch()..start();
    final preloadRes = await llm.preload();
    coldSw.stop();
    expect(preloadRes.isSuccess, isTrue, reason: '${preloadRes.failureOrNull}');
    debugPrint('[QA I3] LLM preload time: ${coldSw.elapsedMilliseconds} ms');

    final params = GenerationParams(
      maxTokens: 32,
      contextSize: config.llmContextSize,
      threads: config.llmThreads,
      numGpuLayers: config.llmNumGpuLayers,
    );
    expect(params.enableThinking, isFalse);

    final warmSw = Stopwatch()..start();
    int? firstMs;
    var count = 0;
    await for (final event in llm.generate(
      const Prompt(
        systemPrompt: 'Tu es un assistant concis.',
        userMessage: "C'est quoi l'edge computing ?",
      ),
      params,
      CancelToken(),
    )) {
      if (event case Success<Token>(:final value)) {
        count++;
        firstMs ??= warmSw.elapsedMilliseconds;
        expect(value.index, greaterThanOrEqualTo(0));
      } else {
        fail('Unexpected LLM failure: ${event.failureOrNull}');
      }
    }
    warmSw.stop();
    expect(count, greaterThan(0));
    final genMs =
        warmSw.elapsedMilliseconds - (firstMs ?? warmSw.elapsedMilliseconds);
    final tps = genMs > 0 ? count * 1000 / genMs : 0.0;
    debugPrint(
      '[QA I3] LLM warm run: first=$firstMs ms, '
      'total=${warmSw.elapsedMilliseconds} ms, '
      'tokens=$count, speed=${tps.toStringAsFixed(2)} t/s',
    );

    // Verify cooperative cancellation budget (< 500 ms).
    final cancelToken = CancelToken();
    final cancelSw = Stopwatch();
    await for (final _ in llm.generate(
      const Prompt(
        systemPrompt: 'Tu es un assistant détaillé.',
        userMessage: 'Explique toute histoire informatique.',
      ),
      params.copyWithMax(128),
      cancelToken,
    )) {
      if (!cancelToken.isCancelled) {
        cancelSw.start();
        cancelToken.cancel();
      }
    }
    cancelSw.stop();
    expect(cancelSw.elapsedMilliseconds, lessThan(500));
  });

  testWidgets('VoskSpeechToTextAdapter resolves native plugin cleanly',
      (tester) async {
    final voskPath = await MethodChannelVoskClient.resolveDefaultModelPath();
    final stt = VoskSpeechToTextAdapter(
      modelPathResolver: () async => voskPath,
    );
    if (!MethodChannelVoskClient.modelDirectoryExists(voskPath)) {
      final res = await stt.preload();
      expect(res.failureOrNull, isA<ModelNotReadyFailure>());
      return;
    }
    expect((await stt.preload()).isSuccess, isTrue);
    expect((await stt.stop()).isSuccess, isTrue);
    await stt.dispose();
  });
}

extension on GenerationParams {
  GenerationParams copyWithMax(int maxTokens) => GenerationParams(
    maxTokens: maxTokens,
    contextSize: contextSize,
    threads: threads,
    numGpuLayers: numGpuLayers,
    temperature: temperature,
  );
}
