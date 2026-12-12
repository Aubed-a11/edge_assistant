/// Riverpod controller driving the Vision classification screen (US-V1/V2).
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/src/state/ea_providers.dart';

/// Immutable UI state for [VisionController].
class VisionState {
  /// Creates a [VisionState].
  const new({
    this.isModelLoaded = false,
    this.isClassifying = false,
    this.preferCloud = false,
    this.lastLabel,
    this.failure,
  });

  /// Whether the vision model is preloaded.
  final bool isModelLoaded;

  /// Whether an image classification request is in flight.
  final bool isClassifying;

  /// Whether the user requested cloud comparison when online.
  final bool preferCloud;

  /// Most recent image classification result.
  final ImageLabel? lastLabel;

  /// Most recent typed failure, if any.
  final Failure? failure;

  /// Returns a copy with overridden fields.
  VisionState copyWith({
    bool? isModelLoaded,
    bool? isClassifying,
    bool? preferCloud,
    ImageLabel? lastLabel,
    Failure? failure,
    bool clearFailure = false,
  }) =>
      VisionState(
        isModelLoaded: isModelLoaded ?? this.isModelLoaded,
        isClassifying: isClassifying ?? this.isClassifying,
        preferCloud: preferCloud ?? this.preferCloud,
        lastLabel: lastLabel ?? this.lastLabel,
        failure: clearFailure ? null : (failure ?? this.failure),
      );
}

/// Manages local/cloud image classification through `ClassifyImage`.
class VisionController extends Notifier<VisionState> {
  static final ImageBytes _samplePhoto = ImageBytes(
    bytes: Uint8List.fromList(const [0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10]),
    width: 224,
    height: 224,
  );

  @override
  VisionState build() {
    final visionPort = ref.watch(visionPortProvider);
    final loaded = visionPort.isLoaded;
    if (!loaded) {
      unawaited(Future<void>.microtask(preload));
    }
    return VisionState(isModelLoaded: loaded);
  }

  /// Preloads the underlying vision engine.
  Future<void> preload() async {
    final res = await ref.read(visionPortProvider).preload();
    if (!ref.mounted) return;
    if (res case Success<void>()) {
      state = state.copyWith(isModelLoaded: true);
    }
  }

  /// Toggles whether cloud comparison is preferred when network is available.
  void setPreferCloud({required bool value}) {
    state = state.copyWith(preferCloud: value);
  }

  /// Classifies [image] (or a deterministic sample in fake-adapter mode).
  Future<void> classify([ImageBytes? image]) async {
    if (state.isClassifying) return;
    state = state.copyWith(isClassifying: true, clearFailure: true);

    final result = await ref.read(classifyImageProvider).execute(
          image ?? _samplePhoto,
          preferCloud: state.preferCloud,
        );
    if (!ref.mounted) return;

    switch (result) {
      case Success<ImageLabel>(:final value):
        await ref.read(pendingOutboxCountProvider.notifier).refresh();
        if (!ref.mounted) return;
        state = state.copyWith(
          isClassifying: false,
          isModelLoaded: true,
          lastLabel: value,
          clearFailure: true,
        );
      case Err<ImageLabel>(:final failure):
        state = state.copyWith(
          isClassifying: false,
          failure: failure,
        );
    }
  }
}

/// Provider exposing [VisionController] state.
final NotifierProvider<VisionController, VisionState> visionControllerProvider =
    NotifierProvider<VisionController, VisionState>(VisionController.new);
