/// Shared contract test suite for all [IntentClassifierPort] adapters.
library;

import 'package:domain/src/common/failure.dart';
import 'package:domain/src/entities/command.dart';
import 'package:domain/src/entities/intent.dart';
import 'package:domain/src/ports/intent_classifier_port.dart';
import 'package:domain/src/testing/contract_harness.dart';

/// Runs the Liskov contract suite against any [IntentClassifierPort].
void runIntentClassifierPortContractTests({
  required ContractGroupFn group,
  required ContractTestFn test,
  required Future<IntentClassifierPort> Function() createPort,
  Future<IntentClassifierPort> Function()? createFailingPort,
}) {
  group('IntentClassifierPort contract', () {
    test('returns null for blank utterances', () async {
      final port = await createPort();
      final res = contractExpectSuccess(
        await port.classify('   \n\t '),
        'blank utterance',
      );
      contractExpectEquals(res, null, 'blank classification result');
    });

    test('classifies allowlisted French commands deterministically', () async {
      final port = await createPort();

      final openApp = contractExpectSuccess(
        await port.classify('Ouvre WhatsApp'),
        'openApp utterance',
      );
      contractExpect(openApp != null, 'openApp intent must not be null');
      contractExpectEquals(openApp!.kind, IntentKind.command, 'openApp.kind');
      contractExpectEquals(
        openApp.command?.type,
        CommandType.openApp,
        'openApp.command.type',
      );
      contractExpect(
        (openApp.command?.parameters['appName'] ?? '').trim().isNotEmpty,
        'openApp must extract appName',
      );

      final alarm = contractExpectSuccess(
        await port.classify('Mets une alarme à 7 h'),
        'setAlarm utterance',
      );
      contractExpect(alarm != null, 'alarm intent must not be null');
      contractExpectEquals(alarm!.kind, IntentKind.command, 'alarm.kind');
      contractExpectEquals(
        alarm.command?.type,
        CommandType.setAlarm,
        'alarm.command.type',
      );
      contractExpectEquals(
        alarm.command?.parameters['hour'],
        '7',
        'alarm hour',
      );
      contractExpectEquals(
        alarm.command?.parameters['minute'],
        '00',
        'alarm minute',
      );

      final wifi = contractExpectSuccess(
        await port.classify('Ouvre le Wi-Fi'),
        'wifi utterance',
      );
      contractExpect(wifi != null, 'wifi intent must not be null');
      contractExpectEquals(wifi!.kind, IntentKind.command, 'wifi.kind');
      contractExpectEquals(
        wifi.command?.type,
        CommandType.openWifiSettings,
        'wifi.command.type',
      );
    });

    test('classifies general questions as IntentKind.question', () async {
      final port = await createPort();
      final question = contractExpectSuccess(
        await port.classify("C'est quoi l'edge computing ?"),
        'question utterance',
      );
      contractExpect(question != null, 'question intent must not be null');
      contractExpectEquals(
        question!.kind,
        IntentKind.question,
        'question.kind',
      );
      contractExpectEquals(question.command, null, 'question.command');
      contractExpectInRange(
        question.confidence,
        0.0,
        1.0,
        'question.confidence',
      );
    });

    if (createFailingPort != null) {
      test('errors map to Failure without throwing uncaught exceptions',
          () async {
        final port = await createFailingPort();
        contractExpectFailure<Intent?, Failure>(
          await port.classify('Ouvre WhatsApp'),
          'failing classifier',
        );
      });
    }
  });
}
