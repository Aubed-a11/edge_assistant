/// In-memory fake implementation of [SpeechToTextPort].
library;

import 'package:domain/src/common/failure.dart';
import 'package:domain/src/common/result.dart';
import 'package:domain/src/entities/transcript.dart';
import 'package:domain/src/ports/speech_to_text_port.dart';

/// Fake [SpeechToTextPort] replaying scripted [Transcript] sequences.
class FakeSpeechToTextPort implements SpeechToTextPort {
  /// Creates a [FakeSpeechToTextPort].
  new({
    this.scriptedTranscripts = const [
      Transcript(
        text: "C'est quoi l'edge computing ?",
        isFinal: true,
      ),
    ],
    this.chunkDelay = Duration.zero,
    this.forcedFailure,
  });

  /// Transcripts emitted sequentially when [listen] is subscribed.
  List<Transcript> scriptedTranscripts;

  /// Optional delay inserted between scripted transcripts.
  Duration chunkDelay;

  /// Optional failure yielded instead of transcripts or returned on [stop].
  Failure? forcedFailure;

  int _stopCount = 0;
  bool _stopped = false;

  /// Number of times [stop] was called.
  int get stopCount => _stopCount;

  @override
  Stream<Result<Transcript>> listen() async* {
    _stopped = false;
    final failure = forcedFailure;
    if (failure != null) {
      yield Err(failure);
      return;
    }

    for (final transcript in scriptedTranscripts) {
      if (_stopped) return;
      if (chunkDelay > Duration.zero) {
        await Future<void>.delayed(chunkDelay);
      }
      if (_stopped) return;
      yield Success(transcript);
    }
  }

  @override
  Future<Result<void>> stop() async {
    _stopCount++;
    _stopped = true;
    final failure = forcedFailure;
    if (failure != null) return Err(failure);
    return const Success(null);
  }
}
