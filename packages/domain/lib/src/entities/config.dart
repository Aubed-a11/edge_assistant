/// Dynamic application and engine configuration entity.
library;

import 'package:domain/src/entities/device_state.dart';
import 'package:meta/meta.dart';

/// Runtime configuration read through `ConfigPort`.
///
/// Thread counts and routing thresholds are never hardcoded inside engines or
/// the router; they always come from this configuration.
@immutable
class Config {
  /// Creates a [Config].
  const new({
    this.llmThreads = 4,
    this.llmContextSize = 2048,
    this.llmMaxTokens = 256,
    this.llmNumGpuLayers = 0,
    this.complexityCharThreshold = 120,
    this.complexityWordThreshold = 20,
    this.mode = AppMode.normal,
    this.localModelName = 'Qwen3.5-0.8B',
    this.localQuantization = 'Q4_K_M',
    this.cloudModelName = 'Qwen3.5-0.8B',
    this.cloudQuantization = 'F16',
    this.syncBatchSize = 25,
    this.reduceMotion = false,
    this.wakeWordEnabled = false,
    this.wakeWordPhrase = 'Hey ENIAD',
  });

  /// CPU thread count passed to the local inference engine.
  final int llmThreads;

  /// Context window size for local and cloud LLM inference.
  final int llmContextSize;

  /// Maximum tokens generated per request.
  final int llmMaxTokens;

  /// GPU layers offloaded (0 on target CPU-only PowerVR hardware).
  final int llmNumGpuLayers;

  /// Character count above which a question is considered complex.
  final int complexityCharThreshold;

  /// Word count above which a question is considered complex.
  final int complexityWordThreshold;

  /// Current execution mode (normal or benchmark test).
  final AppMode mode;

  /// Display/telemetry name of the local LLM.
  final String localModelName;

  /// Quantization label of the local LLM (e.g. `Q4_K_M`).
  final String localQuantization;

  /// Display/telemetry name of the cloud LLM.
  final String cloudModelName;

  /// Quantization/precision label of the cloud LLM (e.g. `F16`).
  final String cloudQuantization;

  /// Maximum number of measurements sent per outbox sync batch.
  final int syncBatchSize;

  /// Accessibility setting disabling motion animations.
  final bool reduceMotion;

  /// Whether continuous hands-free wake-word detection is enabled.
  final bool wakeWordEnabled;

  /// Trigger phrase recognized for hands-free activation.
  final String wakeWordPhrase;

  /// Returns a copy with overridden values.
  Config copyWith({
    int? llmThreads,
    int? llmContextSize,
    int? llmMaxTokens,
    int? llmNumGpuLayers,
    int? complexityCharThreshold,
    int? complexityWordThreshold,
    AppMode? mode,
    String? localModelName,
    String? localQuantization,
    String? cloudModelName,
    String? cloudQuantization,
    int? syncBatchSize,
    bool? reduceMotion,
    bool? wakeWordEnabled,
    String? wakeWordPhrase,
  }) =>
      Config(
        llmThreads: llmThreads ?? this.llmThreads,
        llmContextSize: llmContextSize ?? this.llmContextSize,
        llmMaxTokens: llmMaxTokens ?? this.llmMaxTokens,
        llmNumGpuLayers: llmNumGpuLayers ?? this.llmNumGpuLayers,
        complexityCharThreshold:
            complexityCharThreshold ?? this.complexityCharThreshold,
        complexityWordThreshold:
            complexityWordThreshold ?? this.complexityWordThreshold,
        mode: mode ?? this.mode,
        localModelName: localModelName ?? this.localModelName,
        localQuantization: localQuantization ?? this.localQuantization,
        cloudModelName: cloudModelName ?? this.cloudModelName,
        cloudQuantization: cloudQuantization ?? this.cloudQuantization,
        syncBatchSize: syncBatchSize ?? this.syncBatchSize,
        reduceMotion: reduceMotion ?? this.reduceMotion,
        wakeWordEnabled: wakeWordEnabled ?? this.wakeWordEnabled,
        wakeWordPhrase: wakeWordPhrase ?? this.wakeWordPhrase,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Config &&
          other.llmThreads == llmThreads &&
          other.llmContextSize == llmContextSize &&
          other.llmMaxTokens == llmMaxTokens &&
          other.llmNumGpuLayers == llmNumGpuLayers &&
          other.complexityCharThreshold == complexityCharThreshold &&
          other.complexityWordThreshold == complexityWordThreshold &&
          other.mode == mode &&
          other.localModelName == localModelName &&
          other.localQuantization == localQuantization &&
          other.cloudModelName == cloudModelName &&
          other.cloudQuantization == cloudQuantization &&
          other.syncBatchSize == syncBatchSize &&
          other.reduceMotion == reduceMotion &&
          other.wakeWordEnabled == wakeWordEnabled &&
          other.wakeWordPhrase == wakeWordPhrase);

  @override
  int get hashCode => Object.hash(
        llmThreads,
        llmContextSize,
        llmMaxTokens,
        llmNumGpuLayers,
        complexityCharThreshold,
        complexityWordThreshold,
        mode,
        localModelName,
        localQuantization,
        cloudModelName,
        cloudQuantization,
        syncBatchSize,
        reduceMotion,
        wakeWordEnabled,
        wakeWordPhrase,
      );

  @override
  String toString() =>
      'Config(threads: $llmThreads, mode: $mode, '
      'local: $localModelName/$localQuantization, '
      'wakeWord: $wakeWordEnabled/$wakeWordPhrase)';
}
