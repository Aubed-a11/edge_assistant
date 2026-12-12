/// In-memory fake implementation of [VisionPort].
library;

import 'package:domain/src/common/failure.dart';
import 'package:domain/src/common/result.dart';
import 'package:domain/src/entities/image_label.dart';
import 'package:domain/src/entities/provenance.dart';
import 'package:domain/src/ports/vision_port.dart';

/// Fake [VisionPort] returning deterministic classification labels.
class FakeVisionPort implements VisionPort {
  /// Creates a [FakeVisionPort].
  new({
    bool loaded = true,
    this.defaultLabel = const ImageLabel(
      label: 'ordinateur portable',
      confidence: 0.92,
      provenance: Provenance.local,
      latencyMs: 42,
      modelName: 'EfficientNet-Lite0-int8',
    ),
    this.forcedFailure,
  }) : _isLoaded = loaded;

  /// Synthetic label returned by [classify] when valid bytes are provided.
  ImageLabel defaultLabel;

  /// Optional failure returned by [preload] or [classify].
  Failure? forcedFailure;

  bool _isLoaded;
  int _callCount = 0;

  /// Number of times [classify] has been called.
  int get callCount => _callCount;

  @override
  bool get isLoaded => _isLoaded;

  @override
  Future<Result<void>> preload() async {
    final failure = forcedFailure;
    if (failure != null) return Err(failure);
    _isLoaded = true;
    return const Success(null);
  }

  @override
  Future<Result<ImageLabel>> classify(ImageBytes image) async {
    _callCount++;
    final failure = forcedFailure;
    if (failure != null) return Err(failure);

    if (image.bytes.isEmpty) {
      return const Err(
        ValidationFailure(message: 'Image bytes must not be empty.'),
      );
    }
    if (!_isLoaded) {
      return const Err(
        ModelNotReadyFailure(message: 'Vision model is not loaded.'),
      );
    }

    return Success(defaultLabel);
  }
}
