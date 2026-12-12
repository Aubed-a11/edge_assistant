/// Composition root wiring fake adapters into [EdgeAssistantShell] for I2.
library;

import 'dart:async';

import 'package:domain/domain.dart';
import 'package:domain/fakes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

/// Launches the Edge Assistant application wired to fake adapters in I2.
void main() {
  runApp(buildFakeEdgeAssistantScope());
}

/// Builds a [ProviderScope] pre-wired with in-memory fake adapters.
///
/// Later increments (I3–I5) swap these fake providers for real
/// `engine_llamacpp`, `engine_vosk`, `adapters`, and user `engine_tflite`.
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

  // Preload heavy models in background without blocking app startup (US-T2).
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

/// Root [MaterialApp] configured with `eaTheme()` and French localizations.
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
