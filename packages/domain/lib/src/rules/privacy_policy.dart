/// Pure privacy policy detecting personal data and defaulting to local on
/// doubt.
library;

import 'package:meta/meta.dart';

/// Categories of personal or sensitive signals detected in user text.
enum PrivacySignal {
  /// Email address detected.
  email,

  /// Phone number detected.
  phoneNumber,

  /// Financial or national numeric identifier (IBAN, card, SSN) detected.
  numericIdentifier,

  /// Personal name or direct person reference detected.
  personalName,

  /// Sensitive keyword (password, medical, banking, address) detected.
  sensitiveKeyword,

  /// Ambiguous personal reference (in case of doubt, stay local).
  ambiguousPersonalReference,
}

/// Evaluation result returned by [PrivacyPolicy.evaluate].
@immutable
class PrivacyAssessment {
  /// Creates a [PrivacyAssessment].
  const new({
    required this.signals,
    required this.reason,
  });

  /// Assessment indicating no personal data was detected.
  static const PrivacyAssessment clean = PrivacyAssessment(
    signals: {},
    reason: '',
  );

  /// Detected privacy signals; empty when safe for cloud routing.
  final Set<PrivacySignal> signals;

  /// User-facing French explanation (`Gardé en local : ...`) when sensitive.
  final String reason;

  /// Whether the input must stay strictly on-device.
  bool get isSensitive => signals.isNotEmpty;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PrivacyAssessment &&
          other.reason == reason &&
          _setsEqual(other.signals, signals));

  @override
  int get hashCode => Object.hash(reason, Object.hashAll(signals));

  @override
  String toString() =>
      'PrivacyAssessment(isSensitive: $isSensitive, signals: $signals)';
}

/// Pure rule enforcing US-A3: personal data or doubt never leaves the phone.
class PrivacyPolicy {
  /// Creates a [PrivacyPolicy].
  const new();

  static final RegExp _emailPattern = RegExp(
    r'\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b',
  );

  static final RegExp _frPhonePattern = RegExp(
    r'(?<!\d)0[1-9](?:[\s.-]?\d{2}){4}(?!\d)',
  );

  static final RegExp _intlPhonePattern = RegExp(
    r'(?:\+|00)[1-9]\d{0,2}[\s.-]?(?:\(?\d{1,4}\)?[\s.-]?){2,5}\d{2,4}',
  );

  static final RegExp _ibanPattern = RegExp(
    r'\b[A-Za-z]{2}\d{2}(?:[\s-]?[A-Za-z0-9]){11,30}\b',
  );

  static final RegExp _cardPattern = RegExp(
    r'(?<!\d)(?:\d{4}[\s-]?){3}\d{1,7}(?!\d)',
  );

  static final RegExp _nirPattern = RegExp(
    r'(?<!\d)[12][\s.-]?\d{2}[\s.-]?(?:0[1-9]|1[0-2])[\s.-]?\d{2,3}[\s.-]?\d{3}[\s.-]?\d{3}(?:[\s.-]?\d{2})?(?!\d)',
  );

  static final RegExp _introNamePattern = RegExp(
    r"\b(?:je m'appelle|mon nom est|je suis|c'est)\s+"
    r"([A-ZÀ-ÖØ-Þ][a-zà-öø-ÿ'-]{1,}(?:\s+[A-ZÀ-ÖØ-Þ][a-zà-öø-ÿ'-]{1,})?)",
  );

  static final RegExp _actionNamePattern = RegExp(
    r'\b(?:appelle|contacter?|écris à|ecris à|écrire à|ecrire à|'
    r'envoie(?:r)? à|message à|mail à|pour)\s+'
    "([A-ZÀ-ÖØ-Þ][a-zà-öø-ÿ'-]{1,})",
  );

  static final RegExp _titleNamePattern = RegExp(
    r'\b(?:M\.|Mr|Mme|Mlle|Dr|Docteur|Pr|Professeur)\s+'
    "([A-ZÀ-ÖØ-Þ][a-zà-öø-ÿ'-]{1,})",
  );

  static final RegExp _twoCapitalizedWordsPattern = RegExp(
    r"(?<!^|[.!?]\s)\b([A-ZÀ-ÖØ-Þ][a-zà-öø-ÿ'-]{1,})\s+"
    r"([A-ZÀ-ÖØ-Þ][a-zà-öø-ÿ'-]{1,})\b",
  );

  static const List<String> _sensitiveKeywords = [
    'mot de passe',
    'password',
    'code pin',
    'pin code',
    'iban',
    'bic',
    'carte bancaire',
    'carte bleue',
    'numéro de carte',
    'numero de carte',
    'sécurité sociale',
    'securite sociale',
    'ordonnance',
    'médecin',
    'medecin',
    'diagnostic',
    'dossier médical',
    'dossier medical',
    'salaire',
    'fiche de paie',
    'impôts',
    'impots',
    'mon adresse',
    'mon numéro',
    'mon numero',
    'mon téléphone',
    'mon telephone',
    'mon mail',
    'mon email',
    'ma banque',
    'confidentiel',
    'privé',
    'prive',
    'secret',
    'clé api',
    'cle api',
    'api key',
    'passeport',
    "carte d'identité",
    "carte d'identite",
  ];

  static const List<String> _ambiguousPersonalPhrases = [
    'mon compte',
    'mon rendez-vous',
    'mon patron',
    'ma famille',
    'mon fils',
    'ma fille',
    'ma femme',
    'mon mari',
    'mon collègue',
    'mon collegue',
    'chez moi',
    'ma mère',
    'ma mere',
    'mon père',
    'mon pere',
    'mon frère',
    'mon frere',
    'ma sœur',
    'ma soeur',
    'mon client',
    'notre contrat',
  ];

  static const Set<String> _nonPersonProperNouns = {
    'android',
    'whatsapp',
    'google',
    'chrome',
    'gmail',
    'wifi',
    'wi-fi',
    'paris',
    'france',
    'lyon',
    'marseille',
    'edge',
    'computing',
    'machine',
    'learning',
    'deep',
    'studio',
    'qwen',
    'tecno',
    'spark',
    'galaxy',
    'supabase',
    'flutter',
    'dart',
    'hugging',
    'face',
    'europe',
    'new',
    'york',
    'tcp',
    'udp',
  };

  /// Evaluates [text] for personal data or ambiguous personal references.
  ///
  /// Whenever a signal matches or doubt exists, returns a sensitive
  /// [PrivacyAssessment] forcing local-only execution.
  PrivacyAssessment evaluate(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return PrivacyAssessment.clean;

    final signals = <PrivacySignal>{};
    final labels = <String>[];
    final lower = trimmed.toLowerCase();

    if (_emailPattern.hasMatch(trimmed)) {
      signals.add(PrivacySignal.email);
      labels.add('e-mail');
    }

    if (_frPhonePattern.hasMatch(trimmed) ||
        _intlPhonePattern.hasMatch(trimmed)) {
      signals.add(PrivacySignal.phoneNumber);
      labels.add('numéro de téléphone');
    }

    if (_ibanPattern.hasMatch(trimmed) ||
        _cardPattern.hasMatch(trimmed) ||
        _nirPattern.hasMatch(trimmed)) {
      signals.add(PrivacySignal.numericIdentifier);
      labels.add('identifiant sensible');
    }

    if (_containsAnyPhrase(lower, _sensitiveKeywords)) {
      signals.add(PrivacySignal.sensitiveKeyword);
      labels.add('mot-clé sensible');
    }

    if (_hasPersonalName(trimmed)) {
      signals.add(PrivacySignal.personalName);
      labels.add('nom personnel');
    }

    if (_containsAnyPhrase(lower, _ambiguousPersonalPhrases)) {
      signals.add(PrivacySignal.ambiguousPersonalReference);
      labels.add('référence personnelle');
    }

    if (signals.isEmpty) {
      return PrivacyAssessment.clean;
    }

    return PrivacyAssessment(
      signals: Set<PrivacySignal>.unmodifiable(signals),
      reason: 'Gardé en local : données personnelles détectées '
          '(${labels.join(', ')}).',
    );
  }

  bool _containsAnyPhrase(String lowerText, List<String> phrases) {
    for (final phrase in phrases) {
      final escaped = RegExp.escape(phrase);
      final pattern = RegExp('(?<![a-zà-öø-ÿ0-9])$escaped(?![a-zà-öø-ÿ0-9])');
      if (pattern.hasMatch(lowerText)) return true;
    }
    return false;
  }

  bool _hasPersonalName(String text) {
    for (final match in _introNamePattern.allMatches(text)) {
      final candidate = match.group(1);
      if (candidate != null && !_isWhitelistPhrase(candidate)) {
        return true;
      }
    }
    for (final match in _actionNamePattern.allMatches(text)) {
      final candidate = match.group(1);
      if (candidate != null && !_isWhitelistPhrase(candidate)) {
        return true;
      }
    }
    if (_titleNamePattern.hasMatch(text)) {
      return true;
    }
    for (final match in _twoCapitalizedWordsPattern.allMatches(text)) {
      final first = match.group(1);
      final second = match.group(2);
      if (first != null &&
          second != null &&
          (!_nonPersonProperNouns.contains(first.toLowerCase()) ||
              !_nonPersonProperNouns.contains(second.toLowerCase()))) {
        if (!_isWhitelistPhrase('$first $second')) {
          return true;
        }
      }
    }
    return false;
  }

  bool _isWhitelistPhrase(String phrase) {
    final words = phrase
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty);
    return words.every(_nonPersonProperNouns.contains);
  }
}

bool _setsEqual<T>(Set<T> a, Set<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  return a.containsAll(b);
}
