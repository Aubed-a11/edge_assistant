import 'package:domain/domain.dart';
import 'package:test/test.dart';

void main() {
  const policy = PrivacyPolicy();

  group('PrivacyPolicy', () {
    test('keeps empty and neutral general questions non-sensitive', () {
      expect(policy.evaluate('').isSensitive, isFalse);
      expect(policy.evaluate('   ').isSensitive, isFalse);
      expect(
        policy.evaluate("C'est quoi l'edge computing ?").isSensitive,
        isFalse,
      );
      expect(
        policy
            .evaluate('Quelle est la différence entre TCP et UDP ?')
            .isSensitive,
        isFalse,
      );
      expect(
        policy
            .evaluate('Explique la photosynthèse en deux phrases.')
            .isSensitive,
        isFalse,
      );
      expect(
        policy
            .evaluate('Edge Computing et Machine Learning sur Android Studio.')
            .isSensitive,
        isFalse,
      );
    });

    test('flags email addresses as sensitive', () {
      final assessment = policy.evaluate('Envoie un mail à alice@example.com');
      expect(assessment.isSensitive, isTrue);
      expect(assessment.signals, contains(PrivacySignal.email));
      expect(assessment.reason, startsWith('Gardé en local'));
    });

    test('flags French and international phone numbers', () {
      final fr = policy.evaluate('Appelle le 06 12 34 56 78 ce soir');
      final intl = policy.evaluate('Numéro +33 6 12 34 56 78');

      expect(fr.isSensitive, isTrue);
      expect(fr.signals, contains(PrivacySignal.phoneNumber));
      expect(intl.isSensitive, isTrue);
      expect(intl.signals, contains(PrivacySignal.phoneNumber));
    });

    test('flags IBAN, card numbers, and social security identifiers', () {
      final iban = policy.evaluate('Voici mon FR7630006000011234567890189');
      final card = policy.evaluate('Carte 4532 1234 5678 9012');
      final nir = policy.evaluate('Numéro 1 85 05 75 112 234 56');

      expect(iban.signals, contains(PrivacySignal.numericIdentifier));
      expect(card.signals, contains(PrivacySignal.numericIdentifier));
      expect(nir.signals, contains(PrivacySignal.numericIdentifier));
    });

    test('flags sensitive keywords and ambiguous personal references', () {
      final kw = policy.evaluate('Quel est mon mot de passe wifi ?');
      final doubt = policy.evaluate('Résume les notes de mon rendez-vous.');

      expect(kw.isSensitive, isTrue);
      expect(kw.signals, contains(PrivacySignal.sensitiveKeyword));
      expect(doubt.isSensitive, isTrue);
      expect(doubt.signals, contains(PrivacySignal.ambiguousPersonalReference));
    });

    test('flags personal names and supports PrivacyAssessment equality', () {
      final intro = policy.evaluate("Bonjour, je m'appelle Lucas Martin");
      final title = policy.evaluate('Rendez-vous avec Dr Dupont demain');
      final twoCap = policy.evaluate('Prépare un message pour Claire Moreau');

      expect(intro.signals, contains(PrivacySignal.personalName));
      expect(title.signals, contains(PrivacySignal.personalName));
      expect(twoCap.signals, contains(PrivacySignal.personalName));
      expect(
        intro,
        equals(policy.evaluate("Bonjour, je m'appelle Lucas Martin")),
      );
      expect(intro.hashCode, isA<int>());
      expect(intro.toString(), contains('isSensitive: true'));
    });
  });
}
