/// Secondary port for local and cloud image classification.
///
/// The real TFLite implementation is owned by the user in `engine_tflite`.
library;

import 'package:domain/src/common/result.dart';
import 'package:domain/src/entities/image_label.dart';

/// Contract for image classification engines.
abstract interface class VisionPort {
  /// Whether the vision model is loaded and ready for inference.
  bool get isLoaded;

  /// Preloads the vision model into memory.
  Future<Result<void>> preload();

  /// Classifies [image] and returns the top predicted [ImageLabel].
  Future<Result<ImageLabel>> classify(ImageBytes image);
}
