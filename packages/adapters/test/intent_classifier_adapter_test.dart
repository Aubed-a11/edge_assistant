import 'package:adapters/adapters.dart';
import 'package:domain/contract_tests.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  runIntentClassifierPortContractTests(
    group: group,
    test: test,
    createPort: () async => const RuleBasedIntentClassifierAdapter(),
  );

  group('RuleBasedIntentClassifierAdapter details', () {
    const adapter = RuleBasedIntentClassifierAdapter();

    test('distinguishes general questions containing command keywords',
        () async {
      const questions = [
        'Comment fonctionne le Wi-Fi ?',
        "C'est quoi une alarme réseau ?",
        'Explique pourquoi ouvre WhatsApp consomme peu de RAM',
        'Tu peux expliquer le cloud ?',
      ];

      for (final text in questions) {
        final res = await adapter.classify(text);
        final intent = res.valueOrNull;
        expect(intent, isNotNull, reason: 'Failed on: $text');
        expect(intent!.kind, equals(IntentKind.question), reason: text);
        expect(intent.command, isNull);
      }
    });

    test('extracts alarm hours and minutes cleanly in French variations',
        () async {
      final exact =
          (await adapter.classify('Mets un réveil à 07:05')).valueOrNull;
      expect(exact?.command?.type, equals(CommandType.setAlarm));
      expect(exact?.command?.parameters['hour'], equals('7'));
      expect(exact?.command?.parameters['minute'], equals('05'));

      final hoursWord =
          (await adapter.classify('Règle une alarme pour 6 heures 30'))
              .valueOrNull;
      expect(hoursWord?.command?.type, equals(CommandType.setAlarm));
      expect(hoursWord?.command?.parameters['hour'], equals('6'));
      expect(hoursWord?.command?.parameters['minute'], equals('30'));
    });

    test('extracts app names for multiple French launch verbs', () async {
      final chrome =
          (await adapter.classify("Lance l'application Chrome!")).valueOrNull;
      expect(chrome?.command?.type, equals(CommandType.openApp));
      expect(chrome?.command?.parameters['appName'], equals('chrome'));

      final youtube = (await adapter.classify('Démarre YouTube.')).valueOrNull;
      expect(youtube?.command?.type, equals(CommandType.openApp));
      expect(youtube?.command?.parameters['appName'], equals('youtube'));
    });

    test('strips leading French articles & trailing politeness suffixes',
        () async {
      final cases = <String, String>{
        'Ouvre les paramètres': 'parametres',
        'Ouvre la calculatrice': 'calculatrice',
        "Ouvre l'horloge": 'horloge',
        "Ouvre WhatsApp s'il te plaît": 'whatsapp',
        'Lance mon mail svp': 'mail',
      };
      for (final entry in cases.entries) {
        final intent = (await adapter.classify(entry.key)).valueOrNull;
        expect(
          intent?.command?.type,
          equals(CommandType.openApp),
          reason: entry.key,
        );
        expect(
          intent?.command?.parameters['appName'],
          equals(entry.value),
          reason: entry.key,
        );
      }
    });
  });
}
