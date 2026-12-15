import 'package:adapters/adapters.dart';
import 'package:android_intent_plus/flag.dart';
import 'package:domain/contract_tests.dart';
import 'package:domain/domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _RecordedLaunch {
  const new({
    required this.action,
    this.package,
    this.category,
    this.arguments,
    this.flags,
  });

  final String action;
  final String? package;
  final String? category;
  final Map<String, dynamic>? arguments;
  final List<int>? flags;
}

class _FakeIntentLauncher implements AndroidIntentLauncher {
  final List<_RecordedLaunch> launches = [];
  bool failWifiPanel = false;
  PlatformException? forcedPlatformError;
  bool throwUnexpected = false;

  @override
  Future<void> launch({
    required String action,
    String? package,
    String? category,
    Map<String, dynamic>? arguments,
    List<int>? flags,
  }) async {
    if (throwUnexpected) {
      throw StateError('Intent subsystem crashed');
    }
    if (forcedPlatformError != null) {
      throw forcedPlatformError!;
    }
    if (failWifiPanel && action == 'android.settings.panel.action.WIFI') {
      throw PlatformException(
        code: 'ACTIVITY_NOT_FOUND',
        message: 'Panel unavailable on API 28',
      );
    }
    launches.add(
      _RecordedLaunch(
        action: action,
        package: package,
        category: category,
        arguments: arguments,
        flags: flags,
      ),
    );
  }
}

void main() {
  runPhoneActionPortContractTests(
    group: group,
    test: test,
    createPort: () async => AndroidPhoneActionAdapter(
      launcher: _FakeIntentLauncher(),
    ),
    createRestrictedPort: () async => AndroidPhoneActionAdapter(
      launcher: _FakeIntentLauncher(),
    ),
    createFailingPort: () async => AndroidPhoneActionAdapter(
      launcher: _FakeIntentLauncher()
        ..forcedPlatformError = PlatformException(
          code: 'PERMISSION_DENIED',
          message: 'Denied',
        ),
    ),
  );

  group('AndroidPhoneActionAdapter details', () {
    test('openApp resolves allowlisted package with FLAG_ACTIVITY_NEW_TASK',
        () async {
      final launcher = _FakeIntentLauncher();
      final adapter = AndroidPhoneActionAdapter(launcher: launcher);

      final res = await adapter.execute(
        const Command(
          type: CommandType.openApp,
          rawText: 'Ouvre Paramètres',
          parameters: {'appName': 'Paramètres'},
        ),
      );

      expect(res.isSuccess, isTrue);
      expect(launcher.launches, hasLength(1));
      expect(launcher.launches.single.package, equals('com.android.settings'));
      expect(
        launcher.launches.single.flags,
        contains(Flag.FLAG_ACTIVITY_NEW_TASK),
      );
    });

    test('openApp supports French aliases and camera STILL_IMAGE_CAMERA action',
        () async {
      final launcher = _FakeIntentLauncher();
      final adapter = AndroidPhoneActionAdapter(launcher: launcher);

      final reglages = await adapter.execute(
        const Command(
          type: CommandType.openApp,
          rawText: 'Ouvre les réglages',
          parameters: {'appName': 'réglages'},
        ),
      );
      expect(reglages.isSuccess, isTrue);
      expect(launcher.launches.last.package, equals('com.android.settings'));

      final camera = await adapter.execute(
        const Command(
          type: CommandType.openApp,
          rawText: "Ouvre l'appareil photo",
          parameters: {'appName': 'appareil photo'},
        ),
      );
      expect(camera.isSuccess, isTrue);
      expect(
        launcher.launches.last.action,
        equals(AndroidPhoneActionAdapter.cameraAction),
      );
      expect(launcher.launches.last.package, isNull);
    });

    test('openApp rejects missing name or unallowlisted app cleanly', () async {
      final adapter = AndroidPhoneActionAdapter(
        launcher: _FakeIntentLauncher(),
      );

      final missing = await adapter.execute(
        const Command(type: CommandType.openApp, rawText: 'Ouvre'),
      );
      expect(missing.failureOrNull, isA<ValidationFailure>());

      final unknown = await adapter.execute(
        const Command(
          type: CommandType.openApp,
          rawText: 'Ouvre MalwareApp',
          parameters: {'appName': 'malwareapp'},
        ),
      );
      expect(unknown.failureOrNull, isA<UnsupportedCommandFailure>());
    });

    test('openApp supports phonetic Vosk aliases, fuzzy matching & preserves '
        'security rejection', () async {
      final launcher = _FakeIntentLauncher();
      final adapter = AndroidPhoneActionAdapter(launcher: launcher);

      const expectedPackages = <String, String>{
        'chrono': 'com.google.android.deskclock',
        'chronomètre': 'com.google.android.deskclock',
        'minuteur': 'com.google.android.deskclock',
        'whats app': 'com.whatsapp',
        'ouatsap': 'com.whatsapp',
        'watsap': 'com.whatsapp',
        'youtub': 'com.google.android.youtube',
        'mon whatsapp vite': 'com.whatsapp',
        'youtube music': 'com.google.android.apps.youtube.music',
        'calendrier': 'com.google.android.calendar',
        'galerie': 'com.google.android.apps.photos',
        'fichiers': 'com.google.android.documentsui',
      };

      for (final entry in expectedPackages.entries) {
        final res = await adapter.execute(
          Command(
            type: CommandType.openApp,
            rawText: 'Ouvre ${entry.key}',
            parameters: {'appName': entry.key},
          ),
        );
        expect(res.isSuccess, isTrue, reason: entry.key);
        expect(
          launcher.launches.last.package,
          equals(entry.value),
          reason: entry.key,
        );
      }

      for (final blocked in const [
        'malwareapp',
        'applicationinconnue',
        'formatdisk',
        'banktransfer',
      ]) {
        final res = await adapter.execute(
          Command(
            type: CommandType.openApp,
            rawText: 'Ouvre $blocked',
            parameters: {'appName': blocked},
          ),
        );
        expect(
          res.failureOrNull,
          isA<UnsupportedCommandFailure>(),
          reason: blocked,
        );
      }
    });

    test('setAlarm validates bounds and passes SET_ALARM extras', () async {
      final launcher = _FakeIntentLauncher();
      final adapter = AndroidPhoneActionAdapter(launcher: launcher);

      final badHour = await adapter.execute(
        const Command(
          type: CommandType.setAlarm,
          rawText: 'Alarme 25h',
          parameters: {'hour': '25', 'minute': '00'},
        ),
      );
      expect(badHour.failureOrNull, isA<ValidationFailure>());

      final badMinute = await adapter.execute(
        const Command(
          type: CommandType.setAlarm,
          rawText: 'Alarme 7h75',
          parameters: {'hour': '7', 'minute': '75'},
        ),
      );
      expect(badMinute.failureOrNull, isA<ValidationFailure>());

      final ok = await adapter.execute(
        const Command(
          type: CommandType.setAlarm,
          rawText: 'Mets une alarme à 7 h 05',
          parameters: {'hour': '7', 'minute': '5', 'label': 'Réveil'},
        ),
      );
      expect(
        ok.valueOrNull?.userMessage,
        equals('Alarme configurée pour 7 h 05.'),
      );
      final args = launcher.launches.single.arguments!;
      expect(args['android.intent.extra.alarm.HOUR'], equals(7));
      expect(args['android.intent.extra.alarm.MINUTES'], equals(5));
      expect(args['android.intent.extra.alarm.MESSAGE'], equals('Réveil'));
    });

    test('openWifiSettings falls back to WIFI_SETTINGS on API 28', () async {
      final launcher = _FakeIntentLauncher()..failWifiPanel = true;
      final adapter = AndroidPhoneActionAdapter(launcher: launcher);

      final res = await adapter.execute(
        const Command(
          type: CommandType.openWifiSettings,
          rawText: 'Ouvre le Wi-Fi',
        ),
      );

      expect(res.isSuccess, isTrue);
      expect(
        launcher.launches.single.action,
        equals('android.settings.WIFI_SETTINGS'),
      );
    });

    test('maps PlatformException variants & unexpected errors to Failures',
        () async {
      final launcher = _FakeIntentLauncher()
        ..forcedPlatformError = PlatformException(
          code: 'ACTIVITY_NOT_FOUND',
          message: 'Clock missing',
        );
      final adapter = AndroidPhoneActionAdapter(launcher: launcher);

      final notFound = await adapter.execute(
        const Command(
          type: CommandType.setAlarm,
          rawText: 'Alarme 8h',
          parameters: {'hour': '8'},
        ),
      );
      expect(notFound.failureOrNull, isA<UnsupportedCommandFailure>());

      launcher.forcedPlatformError = PlatformException(
        code: 'OTHER_ERROR',
        message: 'Unknown platform error',
      );
      final other = await adapter.execute(
        const Command(
          type: CommandType.setAlarm,
          rawText: 'Alarme 8h',
          parameters: {'hour': '8'},
        ),
      );
      expect(other.failureOrNull, isA<InferenceFailure>());

      launcher
        ..forcedPlatformError = null
        ..throwUnexpected = true;
      final crash = await adapter.execute(
        const Command(
          type: CommandType.openWifiSettings,
          rawText: 'Wi-Fi',
        ),
      );
      expect(crash.failureOrNull, isA<InferenceFailure>());
    });
  });
}
