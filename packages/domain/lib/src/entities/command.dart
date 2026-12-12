/// Allowlisted phone command and action execution result entities.
library;

import 'package:meta/meta.dart';

/// Allowlisted phone actions executable without invoking the LLM (US-A2).
enum CommandType {
  /// Open an installed Android application by package or app name.
  openApp,

  /// Set an alarm on the device clock app.
  setAlarm,

  /// Open the Android Wi-Fi settings panel.
  openWifiSettings,
}

/// Parsed command extracted from user speech or text.
@immutable
class Command {
  /// Creates a [Command].
  const new({
    required this.type,
    required this.rawText,
    this.parameters = const {},
  });

  /// Allowlisted command type.
  final CommandType type;

  /// Original user utterance that triggered the command.
  final String rawText;

  /// Extracted structured parameters (e.g. `appName`, `hour`, `minute`).
  final Map<String, String> parameters;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Command &&
          other.type == type &&
          other.rawText == rawText &&
          _mapsEqual(other.parameters, parameters));

  @override
  int get hashCode => Object.hash(
        type,
        rawText,
        Object.hashAll(
          parameters.entries.map((e) => Object.hash(e.key, e.value)),
        ),
      );

  @override
  String toString() =>
      'Command(type: $type, parameters: $parameters, rawText: "$rawText")';
}

/// Outcome returned by `PhoneActionPort.execute`.
@immutable
class ActionResult {
  /// Creates an [ActionResult].
  const new({
    required this.executed,
    required this.userMessage,
    required this.commandType,
    this.durationMs = 0,
  });

  /// Whether the Android Intent or system action succeeded.
  final bool executed;

  /// Localized user-facing confirmation or explanation.
  final String userMessage;

  /// Command type that was executed.
  final CommandType commandType;

  /// Execution duration in milliseconds.
  final int durationMs;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ActionResult &&
          other.executed == executed &&
          other.userMessage == userMessage &&
          other.commandType == commandType &&
          other.durationMs == durationMs);

  @override
  int get hashCode =>
      Object.hash(executed, userMessage, commandType, durationMs);

  @override
  String toString() =>
      'ActionResult(executed: $executed, commandType: $commandType, '
      'durationMs: $durationMs)';
}

bool _mapsEqual(Map<String, String> a, Map<String, String> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (b[entry.key] != entry.value) return false;
  }
  return true;
}
