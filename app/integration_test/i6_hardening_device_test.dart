import 'dart:io';
import 'dart:ui';

import 'package:adapters/adapters.dart';
import 'package:application/application.dart';
import 'package:domain/domain.dart';
import 'package:engine_llamacpp/engine_llamacpp.dart';
import 'package:engine_vosk/engine_vosk.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:ui/ui.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Tecno hardware profile, US-A2 command < 200 ms & FlutterTTS native',
    (tester) async {
      final deviceAdapter = AndroidDeviceStateAdapter();
      final stateRes = await deviceAdapter.current();
      expect(stateRes.isSuccess, isTrue, reason: '${stateRes.failureOrNull}');
      final deviceState = stateRes.valueOrNull!;
      expect(deviceState.freeRamMb, greaterThan(0));

      final config = HardwareProfileSelector.select(
        freeRamMb: deviceState.freeRamMb,
        processorCount: Platform.numberOfProcessors,
      );
      expect(config.llmThreads, inInclusiveRange(2, 4));
      debugPrint(
        '[QA I6] DeviceState: network=${deviceState.network.name}, '
        'thermal=${deviceState.thermal.name}, '
        'freeRamMb=${deviceState.freeRamMb}, '
        'threads=${config.llmThreads}, ctx=${config.llmContextSize}',
      );

      const classifier = RuleBasedIntentClassifierAdapter();
      final cmdSw = Stopwatch()..start();
      final intentRes = await classifier.classify('Ouvre WhatsApp');
      cmdSw.stop();
      expect(
        intentRes.valueOrNull?.command?.type,
        equals(CommandType.openApp),
      );
      expect(cmdSw.elapsedMilliseconds, lessThan(200));
      debugPrint(
        '[QA I6] Command classify latency: ${cmdSw.elapsedMilliseconds} ms',
      );

      final tts = FlutterTtsAdapter();
      final ttsSw = Stopwatch()..start();
      final speakRes = await tts.speak('Validation matérielle prête.');
      ttsSw.stop();
      debugPrint(
        '[QA I6] TTS speak (${ttsSw.elapsedMilliseconds} ms): $speakRes',
      );
      expect(
        speakRes.isSuccess || speakRes.failureOrNull is InferenceFailure,
        isTrue,
        reason: 'Unexpected TTS result: $speakRes',
      );
      expect((await tts.stop()).isSuccess, isTrue);
    },
  );

  testWidgets(
    'Real LlamaCpp qwen-q4_k_m, Drift WAL dry-run, UI frames, '
    'cancel < 500 ms & peak RSS < 3 GiB',
    (tester) async {
      final modelPath = await FllamaCppBackend.resolveDefaultModelPath();
      expect(
        File(modelPath).existsSync(),
        isTrue,
        reason: 'GGUF model missing on device at $modelPath',
      );

      final supportDir = await getApplicationSupportDirectory();
      final dbFile = File(p.join(supportDir.path, 'i6_qa_dryrun.sqlite'));
      if (dbFile.existsSync()) dbFile.deleteSync();
      final db = EdgeAssistantDatabase.openFile(dbFile);
      final metrics = DriftMetricsAdapter(db);
      final outbox = DriftOutboxAdapter(db);

      final frameTimings = <FrameTiming>[];
      void onTimings(List<FrameTiming> timings) {
        frameTimings.addAll(timings);
      }

      WidgetsBinding.instance.addTimingsCallback(onTimings);

      addTearDown(() async {
        WidgetsBinding.instance.removeTimingsCallback(onTimings);
        await db.close();
        for (final suffix in const ['', '-wal', '-shm']) {
          final f = File('${dbFile.path}$suffix');
          if (f.existsSync()) f.deleteSync();
        }
      });

      final journalRow =
          await db.customSelect('PRAGMA journal_mode;').getSingle();
      final journalMode = journalRow.read<String>('journal_mode').toLowerCase();
      expect(journalMode, equals('wal'));

      final deviceAdapter = AndroidDeviceStateAdapter();
      final stateRes = await deviceAdapter.current();
      final initialState = stateRes.valueOrNull ??
          const DeviceState(
            network: NetworkType.wifi,
            thermal: ThermalState.normal,
            freeRamMb: 4096,
          );
      final config = HardwareProfileSelector.select(
        freeRamMb: initialState.freeRamMb,
        processorCount: Platform.numberOfProcessors,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: eaTheme(),
          locale: const Locale('fr'),
          supportedLocales: EaLocalizations.supportedLocales,
          localizationsDelegates: EaLocalizations.localizationsDelegates,
          home: const Scaffold(
            body: Center(
              child: EaVoiceOrb(phase: EaOrbPhase.generating),
            ),
          ),
        ),
      );
      await tester.pump();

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
      expect(
        preloadRes.isSuccess,
        isTrue,
        reason: '${preloadRes.failureOrNull}',
      );
      debugPrint('[QA I6] Cold preload: ${coldSw.elapsedMilliseconds} ms');

      final params = GenerationParams(
        maxTokens: 32,
        contextSize: config.llmContextSize,
        threads: config.llmThreads,
        numGpuLayers: config.llmNumGpuLayers,
      );
      expect(params.enableThinking, isFalse);

      final runId = UuidV7.generate();
      const questions = RunBenchmark.defaultQuestions;
      for (var i = 0; i < questions.length; i++) {
        final q = questions[i];
        final curState =
            (await deviceAdapter.current()).valueOrNull ?? initialState;
        final sw = Stopwatch()..start();
        int? firstMs;
        var tokens = 0;
        await for (final event in llm.generate(
          Prompt(
            systemPrompt: 'Tu es un assistant. Réponds en français.',
            userMessage: q,
          ),
          params,
          CancelToken(),
        )) {
          if (event case Success<Token>(:final value)) {
            if (value.text.isNotEmpty) {
              tokens++;
              firstMs ??= sw.elapsedMilliseconds;
            }
          } else {
            fail('LLM generation failed on Q${i + 1}: ${event.failureOrNull}');
          }
        }
        sw.stop();

        final totalMs = sw.elapsedMilliseconds;
        final effectiveFirst = firstMs ?? totalMs;
        final genMs = totalMs - effectiveFirst;
        final tps = genMs > 0
            ? tokens * 1000.0 / genMs
            : (totalMs > 0 ? tokens * 1000.0 / totalMs : 0.0);

        debugPrint(
          '[QA I6] Warm Q${i + 1}: firstMs=$effectiveFirst ms, '
          'totalMs=$totalMs ms, tokens=$tokens, tps=${tps.toStringAsFixed(2)}, '
          'thermal=${curState.thermal.name}',
        );

        final recRes = await metrics.record(
          Measurement(
            id: UuidV7.generate(),
            useCase: UseCaseType.benchmark,
            provenance: Provenance.local,
            model: config.localModelName,
            quantization: config.localQuantization,
            threads: config.llmThreads,
            firstTokenMs: effectiveFirst,
            totalMs: totalMs,
            generatedTokens: tokens,
            tokensPerSecond: tps,
            network: curState.network,
            thermal: curState.thermal,
            routingRule: RoutingRule.testMode,
            benchmarkRunId: runId,
          ),
        );
        expect(recRes.isSuccess, isTrue, reason: '${recRes.failureOrNull}');
        expect(tokens, greaterThan(0));
      }

      // Measure live UI frame build/raster times while llama.cpp generates.
      frameTimings.clear();
      var uiStreamDone = false;
      final uiSub = llm
          .generate(
            const Prompt(
              systemPrompt: 'Tu es un assistant concis.',
              userMessage: 'Définis IA embarquée en une phrase.',
            ),
            params,
            CancelToken(),
          )
          .listen(
            (_) {},
            onDone: () => uiStreamDone = true,
            onError: (_) => uiStreamDone = true,
          );
      final uiFrameSw = Stopwatch()..start();
      while (!uiStreamDone && uiFrameSw.elapsed < const Duration(seconds: 30)) {
        await tester.pump(const Duration(milliseconds: 33));
      }
      await uiSub.cancel();
      final concurrentFrames = List<FrameTiming>.of(frameTimings);

      final pending = (await outbox.pendingCount()).valueOrNull;
      expect(pending, equals(3));
      final csv = (await metrics.exportCsv()).valueOrNull ?? '';
      final csvLines = csv
          .split('\n')
          .where((l) => l.trim().isNotEmpty)
          .toList();
      expect(csvLines, hasLength(4));
      debugPrint(
        '[QA I6] WAL outbox count=$pending, csvLines=${csvLines.length}',
      );

      // Cooperative cancellation latency (< 500 ms).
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
      debugPrint('[QA I6] Cancel latency: ${cancelSw.elapsedMilliseconds} ms');
      expect(cancelSw.elapsedMilliseconds, lessThan(500));

      // Frame timings & Peak RSS checks during concurrent generation.
      if (concurrentFrames.isNotEmpty) {
        final buildsMs = concurrentFrames
            .map((t) => t.buildDuration.inMicroseconds / 1000.0)
            .toList()
          ..sort();
        final rastersMs = concurrentFrames
            .map((t) => t.rasterDuration.inMicroseconds / 1000.0)
            .toList()
          ..sort();
        final totalsMs = concurrentFrames
            .map((t) => t.totalSpan.inMicroseconds / 1000.0)
            .toList()
          ..sort();
        final p95Idx = ((totalsMs.length - 1) * 0.95).floor();
        debugPrint(
          '[QA I6] Concurrent UI frames: count=${concurrentFrames.length}, '
          'maxBuildMs=${buildsMs.last.toStringAsFixed(1)}, '
          'maxRasterMs=${rastersMs.last.toStringAsFixed(1)}, '
          'p95TotalMs=${totalsMs[p95Idx].toStringAsFixed(1)}',
        );
      } else {
        debugPrint('[QA I6] Concurrent UI frames: count=0');
      }

      final currentRssBytes = ProcessInfo.currentRss;
      final peakRssBytes = ProcessInfo.maxRss;
      const maxBudgetBytes = 3 * 1024 * 1024 * 1024;
      final peakMib = (peakRssBytes / (1024 * 1024)).toStringAsFixed(1);
      final currentMib = (currentRssBytes / (1024 * 1024)).toStringAsFixed(1);
      debugPrint(
        '[QA I6] Peak RSS: $peakMib MiB, Current RSS: $currentMib MiB',
      );
      expect(peakRssBytes, lessThan(maxBudgetBytes));
    },
  );

  testWidgets(
      'Native Vosk plugin resolves cleanly when optional model absent',
      (tester) async {
    final voskPath = await MethodChannelVoskClient.resolveDefaultModelPath();
    final stt = VoskSpeechToTextAdapter(
      modelPathResolver: () async => voskPath,
    );
    if (!MethodChannelVoskClient.modelDirectoryExists(voskPath)) {
      final res = await stt.preload();
      expect(res.failureOrNull, isA<ModelNotReadyFailure>());
      debugPrint('[QA I6] Vosk optional model absent at $voskPath (clean)');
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
