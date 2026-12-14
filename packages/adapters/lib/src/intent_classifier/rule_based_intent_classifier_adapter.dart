/// Deterministic French rule-based classifier separating phone commands
/// from general LLM questions (`IntentClassifierPort`).
library;

import 'package:domain/domain.dart';

/// Offline deterministic [IntentClassifierPort] running before any LLM call.
class RuleBasedIntentClassifierAdapter implements IntentClassifierPort {
  /// Creates a [RuleBasedIntentClassifierAdapter].
  const new();

  static final RegExp _multiSpace = RegExp(r'\s+');
  static final RegExp _trailingPunct = RegExp(r'[.!?]+$');
  static final RegExp _leadingArticlePattern = RegExp(
    r'^(?:le|la|les|l|mon|ma|mes|un|une)\s+',
  );
  static final RegExp _trailingPolitePattern = RegExp(
    r'\s+(?:s il te plait|s il vous plait|stp|svp|merci)$',
  );
  static final RegExp _openAppPattern = RegExp(
    r"^(?:ouvre|ouvrir|lance|lancer|demarre|demarrer|execute|executer)\s+(?:l[' ]?application\s+|l[' ]?appli\s+)?(.+)$",
  );
  static final RegExp _alarmTimePattern = RegExp(
    r'(\d{1,2})\s*(?:heures?|h|:)\s*(\d{0,2})',
  );
  static final RegExp _wifiActionVerb = RegExp(
    r'\b(?:ouvre|ouvrir|lance|lancer|active|activer|desactive|desactiver|'
    r'parametre|parametres|reglage|reglages|panneau|affiche|afficher|montre)\b',
  );

  static const List<String> _questionPrefixes = [
    'c est quoi',
    'qu est ce',
    'pourquoi',
    'comment fonctionne',
    'comment marche',
    'explique',
    'definis',
    'que signifie',
    'quel est',
    'quelle est',
    'qui est',
    'est ce que',
  ];

  @override
  Future<Result<Intent?>> classify(String text) async {
    try {
      final rawTrimmed = text.trim();
      if (rawTrimmed.isEmpty) {
        return const Success(null);
      }

      final normalized = _normalize(rawTrimmed);
      if (normalized.isEmpty) {
        return const Success(null);
      }

      if (_looksLikeQuestion(normalized, rawTrimmed)) {
        return const Success(
          Intent(
            kind: IntentKind.question,
            confidence: 0.95,
            matchedRule: 'interrogative-question',
          ),
        );
      }

      if (_matchesWifiSettings(normalized)) {
        return Success(
          Intent(
            kind: IntentKind.command,
            matchedRule: 'wifi-settings',
            command: Command(
              type: CommandType.openWifiSettings,
              rawText: rawTrimmed,
            ),
          ),
        );
      }

      if (_matchesAlarm(normalized)) {
        final params = _extractAlarmParams(normalized);
        return Success(
          Intent(
            kind: IntentKind.command,
            matchedRule: 'set-alarm',
            command: Command(
              type: CommandType.setAlarm,
              rawText: rawTrimmed,
              parameters: Map<String, String>.unmodifiable(params),
            ),
          ),
        );
      }

      final openMatch = _openAppPattern.firstMatch(normalized);
      if (openMatch != null) {
        final appName = _cleanAppName(openMatch.group(1) ?? '');
        if (appName.isNotEmpty) {
          return Success(
            Intent(
              kind: IntentKind.command,
              matchedRule: 'open-app',
              command: Command(
                type: CommandType.openApp,
                rawText: rawTrimmed,
                parameters: Map<String, String>.unmodifiable({
                  'appName': appName,
                }),
              ),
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
    } on Object catch (error) {
      return Err(
        InferenceFailure(
          message: "Échec de classification de l'intention.",
          cause: error,
        ),
      );
    }
  }

  String _cleanAppName(String raw) {
    var result = raw.trim();
    while (true) {
      final stripped = result.replaceFirst(_leadingArticlePattern, '').trim();
      if (stripped == result) break;
      result = stripped;
    }
    return result.replaceFirst(_trailingPolitePattern, '').trim();
  }

  bool _looksLikeQuestion(String normalized, String rawTrimmed) {
    if (rawTrimmed.endsWith('?')) {
      return true;
    }
    for (final prefix in _questionPrefixes) {
      if (normalized == prefix || normalized.startsWith('$prefix ')) {
        return true;
      }
    }
    return false;
  }

  bool _matchesWifiSettings(String normalized) {
    final mentionsWifi =
        normalized.contains('wi-fi') || normalized.contains('wifi');
    if (!mentionsWifi) return false;
    return _wifiActionVerb.hasMatch(normalized) ||
        normalized == 'wifi' ||
        normalized == 'wi-fi';
  }

  bool _matchesAlarm(String normalized) =>
      normalized.contains('alarme') || normalized.contains('reveil');

  Map<String, String> _extractAlarmParams(String normalized) {
    final params = <String, String>{};
    final match = _alarmTimePattern.firstMatch(normalized);
    if (match != null) {
      final rawHour = match.group(1);
      final parsedHour = rawHour == null ? null : int.tryParse(rawHour);
      if (parsedHour != null) {
        params['hour'] = parsedHour.toString();
      }
      final rawMin = (match.group(2) ?? '').trim();
      params['minute'] = rawMin.isEmpty ? '00' : rawMin.padLeft(2, '0');
    }
    return params;
  }

  String _normalize(String input) {
    final folded = _foldFrenchAccents(input.toLowerCase());
    final cleaned = folded
        .replaceAll("'", ' ')
        .replaceAll('\u2019', ' ')
        .replaceAll(_multiSpace, ' ')
        .trim()
        .replaceAll(_trailingPunct, '')
        .trim();
    return cleaned;
  }

  String _foldFrenchAccents(String text) => text
      .replaceAll(RegExp('[àâä]'), 'a')
      .replaceAll('ç', 'c')
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[îï]'), 'i')
      .replaceAll(RegExp('[ôö]'), 'o')
      .replaceAll(RegExp('[ùûü]'), 'u')
      .replaceAll('ÿ', 'y');
}
