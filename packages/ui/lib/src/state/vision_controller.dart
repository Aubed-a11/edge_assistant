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
    this.lastImage,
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

  /// Most recent image passed to classification (for thumbnail preview).
  final ImageBytes? lastImage;

  /// Most recent typed failure, if any.
  final Failure? failure;

  /// Returns a copy with overridden fields.
  VisionState copyWith({
    bool? isModelLoaded,
    bool? isClassifying,
    bool? preferCloud,
    ImageLabel? lastLabel,
    ImageBytes? lastImage,
    Failure? failure,
    bool clearFailure = false,
  }) =>
      VisionState(
        isModelLoaded: isModelLoaded ?? this.isModelLoaded,
        isClassifying: isClassifying ?? this.isClassifying,
        preferCloud: preferCloud ?? this.preferCloud,
        lastLabel: lastLabel ?? this.lastLabel,
        lastImage: lastImage ?? this.lastImage,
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

  /// Classifies [image], or captures/picks one via [visionImagePickerProvider]
  /// (falling back to a deterministic sample in fake-adapter mode).
  Future<void> classify([
    ImageBytes? image,
    VisionImageSource source = VisionImageSource.camera,
  ]) async {
    if (state.isClassifying) return;
    state = state.copyWith(isClassifying: true, clearFailure: true);

    var targetImage = image;
    if (targetImage == null) {
      final picker = ref.read(visionImagePickerProvider);
      if (picker != null) {
        final pickResult = await picker(source);
        if (!ref.mounted) return;
        switch (pickResult) {
          case Success<ImageBytes?>(value: final picked):
            if (picked == null) {
              state = state.copyWith(isClassifying: false);
              return;
            }
            targetImage = picked;
          case Err<ImageBytes?>(:final failure):
            state = state.copyWith(
              isClassifying: false,
              failure: failure,
            );
            return;
        }
      } else {
        targetImage = _samplePhoto;
      }
    }

    final result = await ref.read(classifyImageProvider).execute(
          targetImage,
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
          lastImage: targetImage,
          clearFailure: true,
        );
      case Err<ImageLabel>(:final failure):
        state = state.copyWith(
          isClassifying: false,
          lastImage: targetImage,
          failure: failure,
        );
    }
  }
}

/// Provider exposing [VisionController] state.
final NotifierProvider<VisionController, VisionState> visionControllerProvider =
    NotifierProvider<VisionController, VisionState>(VisionController.new);
