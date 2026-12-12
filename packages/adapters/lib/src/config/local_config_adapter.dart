/// Dynamic local configuration & hardware profile adapter (`ConfigPort`).
library;

import 'dart:math' as math;

import 'package:domain/domain.dart';

/// Computes hardware-tuned defaults without hardcoding engine threads.
class HardwareProfileSelector {
  /// Derives a safe [Config] for the detected RAM and CPU core count.
  ///
  /// - Reserves at least half the efficiency/performance cores (bounded in
  ///   `[2, 4]`) to leave breathing room for Flutter UI and Android OS.
  /// - Shrinks context/token budgets below 2.5 Go free RAM so memory stays well
  ///   under the 2–3 Go cap on entry-level hardware (Galaxy S8 / Tecno Spark 10).
  static Config select({
    required int freeRamMb,
    required int processorCount,
    Config base = const Config(),
  }) {
    final safeCores = processorCount <= 0 ? 4 : processorCount;
    final recommendedThreads =
        safeCores <= 2 ? 2 : (safeCores ~/ 2).clamp(2, 4);

    final tightMemory = freeRamMb > 0 && freeRamMb < 2500;
    final veryTightMemory = freeRamMb > 0 && freeRamMb < 1800;

    final contextSize =
        tightMemory ? math.min(base.llmContextSize, 1024) : base.llmContextSize;
    final maxTokens = veryTightMemory
        ? math.min(base.llmMaxTokens, 128)
        : (tightMemory
            ? math.min(base.llmMaxTokens, 192)
            : base.llmMaxTokens);

    return base.copyWith(
      llmThreads: recommendedThreads,
      llmContextSize: contextSize,
      llmMaxTokens: maxTokens,
      llmNumGpuLayers: 0,
    );
  }
}

/// Mutable in-memory configuration adapter backing [ConfigPort] in I3.
class LocalConfigAdapter implements ConfigPort {
  /// Creates a [LocalConfigAdapter] with optional `initialConfig`.
  new({Config initialConfig = const Config()}) : _config = initialConfig;

  Config _config;

  @override
  Future<Result<Config>> current() =>
      Future<Result<Config>>.syncValue(Success(_config));

  /// Validates and persists [next] as the active configuration.
  Future<Result<Config>> update(Config next) async {
    if (next.llmThreads <= 0 ||
        next.llmContextSize <= 0 ||
        next.llmMaxTokens <= 0 ||
        next.llmNumGpuLayers < 0 ||
        next.complexityCharThreshold <= 0 ||
        next.complexityWordThreshold <= 0) {
      return const Err(
        ValidationFailure(
          message: 'Configuration moteur ou seuils de routage invalides.',
        ),
      );
    }
    _config = next;
    return Success(_config);
  }
}
