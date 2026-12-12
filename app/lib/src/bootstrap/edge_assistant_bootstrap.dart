/// Composition root helpers wiring fake or real engines into
/// [EdgeAssistantApp].
library;

import 'dart:async';
import 'dart:io';

import 'package:adapters/adapters.dart';
import 'package:domain/domain.dart';
import 'package:domain/fakes.dart';
import 'package:edge_assistant/src/scheduling/fifo_model_queue.dart';
import 'package:engine_llamacpp/engine_llamacpp.dart';
import 'package:engine_vosk/engine_vosk.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

/// Launches the Edge Assistant root widget inside a configured [ProviderScope].
class EdgeAssistantApp extends StatelessWidget {
  /// Creates an [EdgeAssistantApp].
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Edge Assistant',
      debugShowCheckedModeBanner: false,
      theme: eaTheme(),
      locale: const Locale('fr'),
      supportedLocales: EaLocalizations.supportedLocales,
      localizationsDelegates: EaLocalizations.localizationsDelegates,
      home: const EdgeAssistantShell(),
    );
  }
}

/// Builds a [ProviderScope] wired exclusively to in-memory fake adapters.
///
/// Retained for pure widget tests and offline UI demos without native models.
ProviderScope buildFakeEdgeAssistantScope() {
  final localLlm = FakeLlmPort(
    loaded: false,
    tokenDelay: const Duration(milliseconds: 25),
  );
  final cloudLlm = FakeLlmPort(
    tokens: const [
      'Réponse ',
      'cloud ',
      'F16 ',
      'pour ',
      'comparaison.',
    ],
    tokenDelay: const Duration(milliseconds: 20),
    serverDurationMs: 42,
  );
  final localVision = FakeVisionPort(loaded: false);
  final cloudVision = FakeVisionPort(
    defaultLabel: const ImageLabel(
      label: 'ordinateur portable',
      confidence: 0.96,
      provenance: Provenance.cloud,
      latencyMs: 135,
      modelName: 'EfficientNet-Lite0-f32',
      serverDurationMs: 38,
    ),
  );
  final outbox = FakeOutboxPort();
  final metrics = FakeMetricsPort(outbox: outbox);
  final remoteStore = FakeRemoteMeasurementStorePort();
  final deviceState = FakeDeviceStatePort();
  final config = FakeConfigPort();

  unawaited(localLlm.preload());
  unawaited(localVision.preload());

  return ProviderScope(
    overrides: [
      localLlmPortProvider.overrideWithValue(localLlm),
      cloudLlmPortProvider.overrideWithValue(cloudLlm),
      speechToTextPortProvider.overrideWithValue(FakeSpeechToTextPort()),
      intentClassifierPortProvider.overrideWithValue(
        FakeIntentClassifierPort(),
      ),
      phoneActionPortProvider.overrideWithValue(FakePhoneActionPort()),
      textToSpeechPortProvider.overrideWithValue(FakeTextToSpeechPort()),
      // Point de branchement utilisateur pour engine_tflite (I3).
      visionPortProvider.overrideWithValue(localVision),
      cloudVisionPortProvider.overrideWithValue(cloudVision),
      metricsPortProvider.overrideWithValue(metrics),
      outboxPortProvider.overrideWithValue(outbox),
      remoteStorePortProvider.overrideWithValue(remoteStore),
      deviceStatePortProvider.overrideWithValue(deviceState),
      configPortProvider.overrideWithValue(config),
      configUpdaterProvider.overrideWithValue((next) async {
        config.config = next;
      }),
      demoDeviceStateUpdaterProvider.overrideWithValue((next) async {
        deviceState.emit(next);
      }),
    ],
    child: const EdgeAssistantApp(),
  );
}

/// Builds the I3 production [ProviderScope] wired to real local engines:
/// llama.cpp (`fllama_cpp`), Vosk STT, rule-based intent classifier, Android
/// Intents, native TTS, and Android hardware/device telemetry.
///
/// Heavy models ([LlmPort] & [VisionPort]) share a [FifoModelQueue] so only one
/// heavy inference runs at a time on mobile SoCs.
///
/// Storage/outbox (`drift`, I4) and Cloud proxy (I5) remain decoupled behind
/// ports until increments I4 and I5.
Future<ProviderScope> buildLocalEnginesEdgeAssistantScope({
  LlmPort? localLlmOverride,
  SpeechToTextPort? speechToTextOverride,
  IntentClassifierPort? intentClassifierOverride,
  PhoneActionPort? phoneActionOverride,
  TextToSpeechPort? ttsOverride,
  VisionPort? visionPortOverride,
  VisionPort? cloudVisionOverride,
  DeviceStatePort? deviceStateOverride,
  ConfigPort? configOverride,
  ConfigUpdater? configUpdaterOverride,
  FifoModelQueue? modelQueue,
  bool preloadInBackground = true,
}) async {
  final queue = modelQueue ?? FifoModelQueue();
  final deviceState = deviceStateOverride ?? AndroidDeviceStateAdapter();

  final stateRes = await deviceState.current();
  final freeRamMb = stateRes.valueOrNull?.freeRamMb ?? 4096;
  final initialConfig = HardwareProfileSelector.select(
    freeRamMb: freeRamMb,
    processorCount: Platform.numberOfProcessors,
  );

  final localConfigAdapter = LocalConfigAdapter(initialConfig: initialConfig);
  final effectiveConfig = configOverride ?? localConfigAdapter;

  final rawLlm =
      localLlmOverride ??
      LlamaCppLlmAdapter(
        preloadParamsResolver: () async {
          final currentRes = await effectiveConfig.current();
          final cfg = currentRes.valueOrNull ?? initialConfig;
          return GenerationParamsSnapshot(
            threads: cfg.llmThreads,
            contextSize: cfg.llmContextSize,
            numGpuLayers: cfg.llmNumGpuLayers,
          );
        },
      );
  final queuedLlm = QueuedLlmPort(delegate: rawLlm, queue: queue);

  final stt = speechToTextOverride ?? VoskSpeechToTextAdapter();
  final intentClassifier =
      intentClassifierOverride ?? const RuleBasedIntentClassifierAdapter();
  final phoneAction = phoneActionOverride ?? AndroidPhoneActionAdapter();
  final tts = ttsOverride ?? FlutterTtsAdapter();

  // Point de branchement utilisateur (I3) : remplacer FakeVisionPort par
  // l'adaptateur TFLite realisé dans `packages/engine_tflite`.
  final rawVision = visionPortOverride ?? FakeVisionPort(loaded: false);
  final queuedVision = QueuedVisionPort(delegate: rawVision, queue: queue);

  // Storage & outbox ports stay in memory until I4 (drift + Supabase).
  final outbox = FakeOutboxPort();
  final metrics = FakeMetricsPort(outbox: outbox);
  final remoteStore = FakeRemoteMeasurementStorePort();

  if (preloadInBackground) {
    unawaited(queuedLlm.preload());
    unawaited(queuedVision.preload());
    if (stt is VoskSpeechToTextAdapter) {
      unawaited(stt.preload());
    }
  }

  return ProviderScope(
    overrides: [
      localLlmPortProvider.overrideWithValue(queuedLlm),
      // Cloud LLM adapter arrives in increment I5.
      cloudLlmPortProvider.overrideWithValue(null),
      speechToTextPortProvider.overrideWithValue(stt),
      intentClassifierPortProvider.overrideWithValue(intentClassifier),
      phoneActionPortProvider.overrideWithValue(phoneAction),
      textToSpeechPortProvider.overrideWithValue(tts),
      visionPortProvider.overrideWithValue(queuedVision),
      cloudVisionPortProvider.overrideWithValue(cloudVisionOverride),
      metricsPortProvider.overrideWithValue(metrics),
      outboxPortProvider.overrideWithValue(outbox),
      remoteStorePortProvider.overrideWithValue(remoteStore),
      deviceStatePortProvider.overrideWithValue(deviceState),
      configPortProvider.overrideWithValue(effectiveConfig),
      configUpdaterProvider.overrideWithValue(
        configUpdaterOverride ??
            (configOverride == null
                ? (next) async {
                    await localConfigAdapter.update(next);
                  }
                : null),
      ),
    ],
    child: const EdgeAssistantApp(),
  );
}
