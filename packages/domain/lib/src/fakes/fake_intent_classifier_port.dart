/// In-memory fake implementation of [IntentClassifierPort].
library;

import 'package:domain/src/common/failure.dart';
import 'package:domain/src/common/result.dart';
import 'package:domain/src/entities/command.dart';
import 'package:domain/src/entities/intent.dart';
import 'package:domain/src/ports/intent_classifier_port.dart';

/// Fake [IntentClassifierPort] matching basic French phone commands.
class FakeIntentClassifierPort implements IntentClassifierPort {
  /// Creates a [FakeIntentClassifierPort].
  new({
    this.customCommands = const {},
    this.forcedFailure,
  });

  /// Exact normalized-lowercase overrides returning a preconfigured [Command].
  final Map<String, Command> customCommands;

  /// Optional failure returned instead of classifying.
  Failure? forcedFailure;

  static final RegExp _openAppPattern = RegExp(
    r'^(?:ouvre|lance|démarre|demarre)\s+(?:l.?application\s+)?(.+)$',
  );

  static final RegExp _alarmTimePattern = RegExp(
    r'(\d{1,2})\s*(?:h|:)\s*(\d{0,2})',
  );

  @override
  Future<Result<Intent?>> classify(String text) async {
    final failure = forcedFailure;
    if (failure != null) return Err(failure);

    final trimmed = text.trim();
    if (trimmed.isEmpty) return const Success(null);

    final lower = trimmed.toLowerCase();
    final custom = customCommands[lower];
    if (custom != null) {
      return Success(
        Intent(
          kind: IntentKind.command,
          command: custom,
          matchedRule: 'custom',
        ),
      );
    }

    if (lower.contains('wi-fi') || lower.contains('wifi')) {
      return Success(
        Intent(
          kind: IntentKind.command,
          command: Command(
            type: CommandType.openWifiSettings,
            rawText: trimmed,
          ),
          matchedRule: 'wifi-settings',
        ),
      );
    }

    if (lower.contains('alarme') ||
        lower.contains('réveil') ||
        lower.contains('reveil')) {
      final params = <String, String>{};
      final timeMatch = _alarmTimePattern.firstMatch(lower);
      if (timeMatch != null) {
        params['hour'] = timeMatch.group(1)!;
        final minute = timeMatch.group(2);
        params['minute'] = (minute == null || minute.isEmpty) ? '00' : minute;
      }
      return Success(
        Intent(
          kind: IntentKind.command,
          command: Command(
            type: CommandType.setAlarm,
            rawText: trimmed,
            parameters: Map<String, String>.unmodifiable(params),
          ),
          matchedRule: 'set-alarm',
        ),
      );
    }

    final openMatch = _openAppPattern.firstMatch(lower);
    if (openMatch != null) {
      final appName = openMatch.group(1)?.trim() ?? '';
      if (appName.isNotEmpty) {
        return Success(
          Intent(
            kind: IntentKind.command,
            command: Command(
              type: CommandType.openApp,
              rawText: trimmed,
              parameters: {'appName': appName},
            ),
            matchedRule: 'open-app',
          ),
        );
      }
    }

    return const Success(
      Intent(
        kind: IntentKind.question,
        confidence: 0.9,
        matchedRule: 'default-question',
      ),
    );
  }
}
