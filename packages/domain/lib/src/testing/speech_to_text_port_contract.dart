/// Shared contract test suite for all [SpeechToTextPort] implementations.
library;

import 'package:domain/src/common/failure.dart';
import 'package:domain/src/common/result.dart';
import 'package:domain/src/entities/transcript.dart';
import 'package:domain/src/ports/speech_to_text_port.dart';
import 'package:domain/src/testing/contract_harness.dart';

/// Runs the Liskov contract suite against any [SpeechToTextPort] adapter.
void runSpeechToTextPortContractTests({
  required ContractGroupFn group,
  required ContractTestFn test,
  required Future<SpeechToTextPort> Function() createPort,
  Future<SpeechToTextPort> Function()? createStreamingPort,
  Future<SpeechToTextPort> Function()? createFailingPort,
  Future<void> Function(SpeechToTextPort port)? disposePort,
}) {
  group('SpeechToTextPort contract', () {
    test('stop is idempotent before any listen session', () async {
      final port = await createPort();
      try {
        contractExpectSuccess(await port.stop(), 'first idle stop');
        contractExpectSuccess(await port.stop(), 'second idle stop');
      } finally {
        await disposePort?.call(port);
      }
    });

    test('listen streams valid transcripts with bounded confidence', () async {
      final port = await createPort();
      try {
        final events = await port.listen().toList();
        contractExpect(
          events.isNotEmpty,
          'listen must emit at least one transcript event',
        );

        final transcripts = <Transcript>[];
        for (var i = 0; i < events.length; i++) {
          final transcript = contractExpectSuccess(
            events[i],
            'transcript event $i',
          );
          contractExpectInRange(
            transcript.confidence,
            0.0,
            1.0,
            'transcript.confidence',
          );
          transcripts.add(transcript);
        }

        contractExpect(
          transcripts.any((t) => t.isFinal),
          'Completed utterance stream must emit a final transcript',
        );
        contractExpect(
          transcripts.any((t) => t.text.trim().isNotEmpty),
          'Transcript stream must contain recognized non-empty text',
        );
        contractExpectSuccess(await port.stop(), 'post-listen stop');
      } finally {
        await disposePort?.call(port);
      }
    });

    if (createStreamingPort != null) {
      test('stop cleanly closes an active listening stream', () async {
        final port = await createStreamingPort();
        try {
          final collected = <Result<Transcript>>[];
          final doneFuture = port.listen().forEach(collected.add);
          await Future<void>.delayed(const Duration(milliseconds: 5));
          contractExpectSuccess(await port.stop(), 'active stop');
          await doneFuture.timeout(const Duration(milliseconds: 500));
        } finally {
          await disposePort?.call(port);
        }
      });
    }

    if (createFailingPort != null) {
      test('listen emits Failure cleanly when STT backend fails', () async {
        final port = await createFailingPort();
        try {
          final events = await port.listen().toList();
          contractExpect(events.isNotEmpty, 'Expected Err on failing STT');
          contractExpectFailure<Transcript, Failure>(
            events.first,
            'failing STT listen',
          );
        } finally {
          await disposePort?.call(port);
        }
      });
    }
  });
}
