/// Secondary port for sentence-by-sentence speech synthesis.
library;

import 'package:domain/src/common/result.dart';

/// Contract for native text-to-speech playback.
abstract interface class TextToSpeechPort {
  /// Speaks a single complete [sentence] aloud.
  Future<Result<void>> speak(String sentence);

  /// Immediately halts active speech synthesis.
  Future<Result<void>> stop();
}
