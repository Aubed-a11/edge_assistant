/// Secondary port for local and cloud LLM streaming inference.
library;

import 'package:domain/src/common/cancel_token.dart';
import 'package:domain/src/common/result.dart';
import 'package:domain/src/entities/prompt.dart';
import 'package:domain/src/entities/token.dart';

/// Contract for language model inference (local llama.cpp or cloud proxy).
abstract interface class LlmPort {
  /// Whether the underlying model is loaded and ready for inference.
  bool get isLoaded;

  /// Preloads the model weights into memory without blocking the UI thread.
  Future<Result<void>> preload();

  /// Streams generated [Token] chunks for [prompt] with cooperative
  /// cancellation via [cancelToken].
  Stream<Result<Token>> generate(
    Prompt prompt,
    GenerationParams params,
    CancelToken cancelToken,
  );
}
