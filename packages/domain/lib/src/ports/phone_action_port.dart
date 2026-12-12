/// Secondary port for executing allowlisted Android device commands.
library;

import 'package:domain/src/common/result.dart';
import 'package:domain/src/entities/command.dart';

/// Contract for phone action execution (Android Intents).
abstract interface class PhoneActionPort {
  /// Executes an allowlisted [command] directly on the device.
  Future<Result<ActionResult>> execute(Command command);
}
