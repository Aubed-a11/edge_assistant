/// Secondary port for streaming speech-to-text transcription.
library;

import 'package:domain/src/common/result.dart';
import 'package:domain/src/entities/transcript.dart';

/// Contract for on-device speech recognition engines (e.g. Vosk).
abstract interface class SpeechToTextPort {
  /// Begins capturing microphone audio and streaming partial/final transcripts.
  Stream<Result<Transcript>> listen();

  /// Stops audio capture and closes the active listening session.
  Future<Result<void>> stop();
}
