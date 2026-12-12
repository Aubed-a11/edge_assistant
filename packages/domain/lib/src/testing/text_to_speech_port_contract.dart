/// Shared contract test suite for all [TextToSpeechPort] implementations.
library;

import 'package:domain/src/common/failure.dart';
import 'package:domain/src/ports/text_to_speech_port.dart';
import 'package:domain/src/testing/contract_harness.dart';

/// Runs the Liskov contract suite against any [TextToSpeechPort] adapter.
void runTextToSpeechPortContractTests({
  required ContractGroupFn group,
  required ContractTestFn test,
  required Future<TextToSpeechPort> Function() createPort,
  Future<TextToSpeechPort> Function()? createFailingPort,
  Future<void> Function(TextToSpeechPort port)? disposePort,
}) {
  group('TextToSpeechPort contract', () {
    test('speak synthesizes a valid French sentence cleanly', () async {
      final port = await createPort();
      try {
        contractExpectSuccess(
          await port.speak("L'edge computing traite les données en local."),
          'speak valid sentence',
        );
      } finally {
        await disposePort?.call(port);
      }
    });

    test('speak handles whitespace-only sentences without throwing', () async {
      final port = await createPort();
      try {
        final res = await port.speak('   ');
        contractExpect(
          res.isSuccess || res.isFailure,
          'Empty TTS input must return a typed Result',
        );
      } finally {
        await disposePort?.call(port);
      }
    });

    test('stop is idempotent and completes cleanly', () async {
      final port = await createPort();
      try {
        contractExpectSuccess(await port.stop(), 'first stop');
        contractExpectSuccess(await port.stop(), 'second stop');
      } finally {
        await disposePort?.call(port);
      }
    });

    if (createFailingPort != null) {
      test('errors map to Failure without throwing uncaught exceptions',
          () async {
        final port = await createFailingPort();
        try {
          contractExpectFailure<void, Failure>(
            await port.speak('Bonjour.'),
            'failing TTS speak',
          );
          contractExpectFailure<void, Failure>(
            await port.stop(),
            'failing TTS stop',
          );
        } finally {
          await disposePort?.call(port);
        }
      });
    }
  });
}
