/// Shared contract test suite for all [PhoneActionPort] implementations.
library;

import 'package:domain/src/common/failure.dart';
import 'package:domain/src/entities/command.dart';
import 'package:domain/src/ports/phone_action_port.dart';
import 'package:domain/src/testing/contract_harness.dart';

/// Runs the Liskov contract suite against any [PhoneActionPort] adapter.
void runPhoneActionPortContractTests({
  required ContractGroupFn group,
  required ContractTestFn test,
  required Future<PhoneActionPort> Function() createPort,
  Future<PhoneActionPort> Function()? createRestrictedPort,
  Future<PhoneActionPort> Function()? createFailingPort,
  Command? disallowedCommand,
  int maxLatencyMs = 200,
}) {
  group('PhoneActionPort contract', () {
    test('executes allowlisted openApp, setAlarm and openWifiSettings under '
        '${maxLatencyMs}ms', () async {
      final port = await createPort();
      const commands = [
        Command(
          type: CommandType.openApp,
          rawText: 'Ouvre WhatsApp',
          parameters: {'appName': 'whatsapp'},
        ),
        Command(
          type: CommandType.setAlarm,
          rawText: 'Mets une alarme à 7 h',
          parameters: {'hour': '7', 'minute': '00'},
        ),
        Command(
          type: CommandType.openWifiSettings,
          rawText: 'Ouvre le Wi-Fi',
        ),
      ];

      for (final command in commands) {
        final sw = Stopwatch()..start();
        final result = contractExpectSuccess(
          await port.execute(command),
          'execute ${command.type.name}',
        );
        sw.stop();

        contractExpect(
          result.executed,
          'Expected executed=true for ${command.type.name}',
        );
        contractExpect(
          result.userMessage.trim().isNotEmpty,
          'ActionResult.userMessage must not be empty',
        );
        contractExpectEquals(
          result.commandType,
          command.type,
          'ActionResult.commandType',
        );
        contractExpect(
          result.durationMs >= 0,
          'ActionResult.durationMs must be non-negative',
        );
        contractExpect(
          sw.elapsedMilliseconds < maxLatencyMs,
          '${command.type.name} exceeded ${maxLatencyMs}ms budget '
          '(${sw.elapsedMilliseconds} ms)',
        );
      }
    });

    if (createRestrictedPort != null || disallowedCommand != null) {
      test('rejects non-allowlisted command with typed Failure', () async {
        final port = await (createRestrictedPort ?? createPort).call();
        final cmd =
            disallowedCommand ??
            const Command(
              type: CommandType.openApp,
              rawText: 'Ouvre ApplicationInconnue',
              parameters: {'appName': 'applicationinconnue'},
            );
        contractExpectFailure<ActionResult, UnsupportedCommandFailure>(
          await port.execute(cmd),
          'non-allowlisted command rejection',
        );
      });
    }

    if (createFailingPort != null) {
      test('errors map to Failure without throwing uncaught exceptions',
          () async {
        final port = await createFailingPort();
        contractExpectFailure<ActionResult, Failure>(
          await port.execute(
            const Command(
              type: CommandType.openWifiSettings,
              rawText: 'Ouvre le Wi-Fi',
            ),
          ),
          'failing PhoneActionPort',
        );
      });
    }
  });
}
