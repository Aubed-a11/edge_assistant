/// Android Intent adapter implementing allowlisted [PhoneActionPort] actions.
library;

import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';
import 'package:domain/domain.dart';
import 'package:flutter/services.dart';

/// Abstraction over platform Android Intent dispatching for testability.
abstract interface class AndroidIntentLauncher {
  /// Dispatches an Android Intent with explicit [action], target [package],
  /// optional [category], [arguments], and [flags].
  Future<void> launch({
    required String action,
    String? package,
    String? category,
    Map<String, dynamic>? arguments,
    List<int>? flags,
  });
}

/// Production [AndroidIntentLauncher] backed by `android_intent_plus`.
class DefaultAndroidIntentLauncher implements AndroidIntentLauncher {
  /// Creates a [DefaultAndroidIntentLauncher].
  const new();

  @override
  Future<void> launch({
    required String action,
    String? package,
    String? category,
    Map<String, dynamic>? arguments,
    List<int>? flags,
  }) {
    final intent = AndroidIntent(
      action: action,
      package: package,
      category: category,
      arguments: arguments,
      flags: flags,
    );
    return intent.launch();
  }
}

/// Executes strictly allowlisted device commands via Android Intents (US-A2).
class AndroidPhoneActionAdapter implements PhoneActionPort {
  /// Creates an [AndroidPhoneActionAdapter].
  new({
    AndroidIntentLauncher? launcher,
    Map<String, String>? allowedApps,
  }) : _launcher = launcher ?? const DefaultAndroidIntentLauncher(),
       _allowedApps = Map<String, String>.unmodifiable(
         allowedApps ?? defaultAllowedApps,
       );

  /// Action marker used when launching the camera app via explicit intent.
  static const String cameraAction =
      'android.media.action.STILL_IMAGE_CAMERA';

  /// Default allowlist mapping normalized & phonetic aliases to Android
  /// package IDs.
  static const Map<String, String> defaultAllowedApps = {
    'whatsapp': 'com.whatsapp',
    'whats app': 'com.whatsapp',
    'whatsap': 'com.whatsapp',
    'watsap': 'com.whatsapp',
    'watsapp': 'com.whatsapp',
    'what s app': 'com.whatsapp',
    'what s up': 'com.whatsapp',
    'whatsup': 'com.whatsapp',
    'ouatsap': 'com.whatsapp',
    'ouatssap': 'com.whatsapp',
    'ouat sap': 'com.whatsapp',
    'ouats app': 'com.whatsapp',
    'wat sap': 'com.whatsapp',
    'wats app': 'com.whatsapp',
    'whatsapp business': 'com.whatsapp',
    'wa': 'com.whatsapp',
    'chrome': 'com.android.chrome',
    'google chrome': 'com.android.chrome',
    'google': 'com.android.chrome',
    'navigateur': 'com.android.chrome',
    'browser': 'com.android.chrome',
    'web': 'com.android.chrome',
    'internet': 'com.android.chrome',
    'crome': 'com.android.chrome',
    'krome': 'com.android.chrome',
    'phoenix': 'com.android.chrome',
    'youtube': 'com.google.android.youtube',
    'you tube': 'com.google.android.youtube',
    'youtubes': 'com.google.android.youtube',
    'utube': 'com.google.android.youtube',
    'yt': 'com.google.android.youtube',
    'video': 'com.google.android.youtube',
    'videos': 'com.google.android.youtube',
    'youtube music': 'com.google.android.apps.youtube.music',
    'yt music': 'com.google.android.apps.youtube.music',
    'you tube music': 'com.google.android.apps.youtube.music',
    'maps': 'com.google.android.apps.maps',
    'map': 'com.google.android.apps.maps',
    'google maps': 'com.google.android.apps.maps',
    'google map': 'com.google.android.apps.maps',
    'carte': 'com.google.android.apps.maps',
    'cartes': 'com.google.android.apps.maps',
    'gps': 'com.google.android.apps.maps',
    'navigation': 'com.google.android.apps.maps',
    'itineraire': 'com.google.android.apps.maps',
    'parametres': 'com.android.settings',
    'parametre': 'com.android.settings',
    'reglages': 'com.android.settings',
    'reglage': 'com.android.settings',
    'settings': 'com.android.settings',
    'setting': 'com.android.settings',
    'config': 'com.android.settings',
    'configuration': 'com.android.settings',
    'options': 'com.android.settings',
    'preferences': 'com.android.settings',
    'horloge': 'com.google.android.deskclock',
    'clock': 'com.google.android.deskclock',
    'chrono': 'com.google.android.deskclock',
    'chronometre': 'com.google.android.deskclock',
    'stopwatch': 'com.google.android.deskclock',
    'minuteur': 'com.google.android.deskclock',
    'minuterie': 'com.google.android.deskclock',
    'timer': 'com.google.android.deskclock',
    'reveil': 'com.google.android.deskclock',
    'alarme': 'com.google.android.deskclock',
    'alarmes': 'com.google.android.deskclock',
    'montre': 'com.google.android.deskclock',
    'heure': 'com.google.android.deskclock',
    'calculatrice': 'com.google.android.calculator',
    'calculator': 'com.google.android.calculator',
    'calculette': 'com.google.android.calculator',
    'calcul': 'com.google.android.calculator',
    'calc': 'com.google.android.calculator',
    'gmail': 'com.google.android.gm',
    'g mail': 'com.google.android.gm',
    'mail': 'com.google.android.gm',
    'mails': 'com.google.android.gm',
    'email': 'com.google.android.gm',
    'emails': 'com.google.android.gm',
    'e mail': 'com.google.android.gm',
    'courriel': 'com.google.android.gm',
    'courriels': 'com.google.android.gm',
    'boite mail': 'com.google.android.gm',
    'spotify': 'com.spotify.music',
    'musique': 'com.spotify.music',
    'music': 'com.spotify.music',
    'messages': 'com.google.android.apps.messaging',
    'message': 'com.google.android.apps.messaging',
    'sms': 'com.google.android.apps.messaging',
    'texto': 'com.google.android.apps.messaging',
    'textos': 'com.google.android.apps.messaging',
    'messagerie': 'com.google.android.apps.messaging',
    'mms': 'com.google.android.apps.messaging',
    'telephone': 'com.google.android.dialer',
    'tel': 'com.google.android.dialer',
    'appel': 'com.google.android.dialer',
    'appels': 'com.google.android.dialer',
    'phone': 'com.google.android.dialer',
    'dialer': 'com.google.android.dialer',
    'clavier': 'com.google.android.dialer',
    'contacts': 'com.google.android.contacts',
    'contact': 'com.google.android.contacts',
    'repertoire': 'com.google.android.contacts',
    'annuaire': 'com.google.android.contacts',
    'appareil photo': cameraAction,
    'appareil': cameraAction,
    'camera': cameraAction,
    'cam': cameraAction,
    'photo': cameraAction,
    'photos': cameraAction,
    'selfie': cameraAction,
    'calendrier': 'com.google.android.calendar',
    'calendar': 'com.google.android.calendar',
    'agenda': 'com.google.android.calendar',
    'play store': 'com.android.vending',
    'playstore': 'com.android.vending',
    'store': 'com.android.vending',
    'google play': 'com.android.vending',
    'boutique': 'com.android.vending',
    'galerie': 'com.google.android.apps.photos',
    'gallery': 'com.google.android.apps.photos',
    'google photos': 'com.google.android.apps.photos',
    'album': 'com.google.android.apps.photos',
    'fichiers': 'com.google.android.documentsui',
    'fichier': 'com.google.android.documentsui',
    'files': 'com.google.android.documentsui',
    'gestionnaire de fichiers': 'com.google.android.documentsui',
    'explorateur': 'com.google.android.documentsui',
    'notes': 'com.google.android.keep',
    'note': 'com.google.android.keep',
    'keep': 'com.google.android.keep',
    'bloc notes': 'com.google.android.keep',
  };

  final AndroidIntentLauncher _launcher;
  final Map<String, String> _allowedApps;

  @override
  Future<Result<ActionResult>> execute(Command command) async {
    final sw = Stopwatch()..start();
    try {
      final message = switch (command.type) {
        CommandType.openApp => await _openApp(command),
        CommandType.setAlarm => await _setAlarm(command),
        CommandType.openWifiSettings => await _openWifiSettings(),
      };
      sw.stop();

      return message.fold<Result<ActionResult>>(
        onSuccess: (userMsg) => Success(
          ActionResult(
            executed: true,
            userMessage: userMsg,
            commandType: command.type,
            durationMs: sw.elapsedMilliseconds,
          ),
        ),
        onFailure: Err.new,
      );
    } on PlatformException catch (error) {
      return Err(_mapPlatformError(error));
    } on Object catch (error) {
      return Err(
        InferenceFailure(
          message: "Impossible d'exécuter l'action demandée.",
          cause: error,
        ),
      );
    }
  }

  Future<Result<String>> _openApp(Command command) async {
    final rawApp = (command.parameters['appName'] ?? '').trim();
    if (rawApp.isEmpty) {
      return const Err(
        ValidationFailure(message: "Nom d'application manquant."),
      );
    }

    final normalized = _normalizeKey(rawApp);
    final packageName = _resolvePackage(normalized);
    if (packageName == null) {
      return Err(
        UnsupportedCommandFailure(
          message: 'Application hors liste blanche ou inconnue : $rawApp.',
        ),
      );
    }

    if (packageName == cameraAction) {
      await _launcher.launch(
        action: cameraAction,
        flags: const [Flag.FLAG_ACTIVITY_NEW_TASK],
      );
    } else {
      await _launcher.launch(
        action: 'android.intent.action.MAIN',
        package: packageName,
        category: 'android.intent.category.LAUNCHER',
        flags: const [Flag.FLAG_ACTIVITY_NEW_TASK],
      );
    }

    return Success('Ouverture de $rawApp.');
  }

  String? _resolvePackage(String normalized) {
    if (normalized.isEmpty) return null;

    // 1. Exact alias hit.
    final exact = _allowedApps[normalized];
    if (exact != null) return exact;

    // 2. Space-collapsed match (e.g. "whats app" vs "whatsapp", "playstore").
    final compact = normalized.replaceAll(' ', '');
    for (final entry in _allowedApps.entries) {
      if (entry.key.replaceAll(' ', '') == compact) {
        return entry.value;
      }
    }

    // 3. Whole-word / phrase containment inside extra filler words
    //    (e.g. "mon whatsapp rapide" -> whatsapp). Pick longest alias first.
    final sortedKeys = _allowedApps.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final key in sortedKeys) {
      if (key.length < 3) continue;
      if (RegExp('(?:^| )${RegExp.escape(key)}(?:\$| )').hasMatch(normalized)) {
        return _allowedApps[key];
      }
    }

    // 4. Bounded Levenshtein fuzzy match strictly against allowlist keys
    //    of length >= 5 so typos or Vosk phonetic slips still resolve safely.
    final candidates = <String>{
      normalized,
      ...normalized.split(' ').where((t) => t.length >= 5),
    };
    var bestDist = 1 << 20;
    String? bestPkg;
    var tied = false;

    for (final probe in candidates) {
      if (probe.length < 5) continue;
      for (final entry in _allowedApps.entries) {
        final key = entry.key;
        if (key.length < 5) continue;
        final maxLen = probe.length > key.length ? probe.length : key.length;
        final maxDist = maxLen >= 7 ? 2 : 1;
        if ((probe.length - key.length).abs() > maxDist) continue;

        final dist = _levenshtein(probe, key);
        if (dist <= maxDist && dist / maxLen <= 0.30) {
          if (dist < bestDist) {
            bestDist = dist;
            bestPkg = entry.value;
            tied = false;
          } else if (dist == bestDist && entry.value != bestPkg) {
            tied = true;
          }
        }
      }
    }

    if (!tied && bestPkg != null) {
      return bestPkg;
    }
    return null;
  }

  int _levenshtein(String a, String b) {
    final m = a.length;
    final n = b.length;
    var prev = List<int>.generate(n + 1, (j) => j);
    var curr = List<int>.filled(n + 1, 0);

    for (var i = 1; i <= m; i++) {
      curr[0] = i;
      for (var j = 1; j <= n; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        final del = prev[j] + 1;
        final ins = curr[j - 1] + 1;
        final sub = prev[j - 1] + cost;
        var minVal = del < ins ? del : ins;
        if (sub < minVal) minVal = sub;
        curr[j] = minVal;
      }
      final tmp = prev;
      prev = curr;
      curr = tmp;
    }
    return prev[n];
  }

  Future<Result<String>> _setAlarm(Command command) async {
    final hour = int.tryParse(command.parameters['hour'] ?? '');
    final minuteStr = command.parameters['minute'];
    final minute = minuteStr == null ? 0 : int.tryParse(minuteStr);

    if (hour == null || hour < 0 || hour > 23) {
      return const Err(
        ValidationFailure(message: "Heure d'alarme invalide (0-23 attendu)."),
      );
    }
    if (minute == null || minute < 0 || minute > 59) {
      return const Err(
        ValidationFailure(
          message: "Minutes d'alarme invalides (0-59 attendu).",
        ),
      );
    }

    final label = command.parameters['label']?.trim();
    final args = <String, dynamic>{
      'android.intent.extra.alarm.HOUR': hour,
      'android.intent.extra.alarm.MINUTES': minute,
      'android.intent.extra.alarm.SKIP_UI': false,
      if (label != null && label.isNotEmpty)
        'android.intent.extra.alarm.MESSAGE': label,
    };

    await _launcher.launch(
      action: 'android.intent.action.SET_ALARM',
      arguments: args,
      flags: const [Flag.FLAG_ACTIVITY_NEW_TASK],
    );

    final formattedMin = minute.toString().padLeft(2, '0');
    return Success('Alarme configurée pour $hour h $formattedMin.');
  }

  Future<Result<String>> _openWifiSettings() async {
    try {
      await _launcher.launch(
        action: 'android.settings.panel.action.WIFI',
        flags: const [Flag.FLAG_ACTIVITY_NEW_TASK],
      );
    } on PlatformException {
      // Fallback for API 28 (Galaxy S8) without Settings.Panel.
      await _launcher.launch(
        action: 'android.settings.WIFI_SETTINGS',
        flags: const [Flag.FLAG_ACTIVITY_NEW_TASK],
      );
    }
    return const Success('Ouverture du panneau Wi-Fi.');
  }

  Failure _mapPlatformError(PlatformException error) {
    final code = error.code.toUpperCase();
    final msg = error.message ?? error.code;
    if (code.contains('PERMISSION')) {
      return PermissionFailure(message: msg, cause: error);
    }
    if (code.contains('NOT_FOUND') || code.contains('UNABLE')) {
      return UnsupportedCommandFailure(message: msg, cause: error);
    }
    return InferenceFailure(message: msg, cause: error);
  }

  String _normalizeKey(String raw) => raw
      .toLowerCase()
      .replaceAll("'", ' ')
      .replaceAll('\u2019', ' ')
      .replaceAll('-', ' ')
      .replaceAll(RegExp('[àâä]'), 'a')
      .replaceAll('ç', 'c')
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[îï]'), 'i')
      .replaceAll(RegExp('[ôö]'), 'o')
      .replaceAll(RegExp('[ùûü]'), 'u')
      .replaceAll('ÿ', 'y')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
