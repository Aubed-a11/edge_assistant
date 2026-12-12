/// In-memory fake implementation of [PhoneActionPort].
library;

import 'package:domain/src/common/failure.dart';
import 'package:domain/src/common/result.dart';
import 'package:domain/src/entities/command.dart';
import 'package:domain/src/ports/phone_action_port.dart';

/// Fake [PhoneActionPort] recording executed phone commands.
class FakePhoneActionPort implements PhoneActionPort {
  /// Creates a [FakePhoneActionPort].
  new({
    this.supportedCommands = const {
      CommandType.openApp,
      CommandType.setAlarm,
      CommandType.openWifiSettings,
    },
    this.forcedFailure,
  });

  /// Subset of [CommandType] values accepted by this fake.
  final Set<CommandType> supportedCommands;

  /// Commands successfully passed to [execute].
  final List<Command> executedCommands = [];

  /// Optional failure returned instead of executing.
  Failure? forcedFailure;

  @override
  Future<Result<ActionResult>> execute(Command command) async {
    final failure = forcedFailure;
    if (failure != null) return Err(failure);

    if (!supportedCommands.contains(command.type)) {
      return Err(
        UnsupportedCommandFailure(
          message: 'Commande non prise en charge : ${command.type.name}.',
        ),
      );
    }

    executedCommands.add(command);
    final label = switch (command.type) {
      CommandType.openApp =>
        "Ouverture de ${command.parameters['appName'] ?? "l'application"}.",
      CommandType.setAlarm => 'Alarme réglée.',
      CommandType.openWifiSettings => 'Ouverture des paramètres Wi-Fi.',
    };

    return Success(
      ActionResult(
        executed: true,
        userMessage: label,
        commandType: command.type,
        durationMs: 12,
      ),
    );
  }
}
