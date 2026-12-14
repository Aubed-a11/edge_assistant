import 'dart:async';
import 'dart:io';

import 'package:adapters/adapters.dart';
import 'package:domain/domain.dart';
import 'package:domain/fakes.dart';
import 'package:edge_assistant/main.dart';
import 'package:edge_assistant/src/export/local_csv_file_exporter.dart';
import 'package:edge_assistant/src/intents/native_android_intent_launcher.dart';
import 'package:edge_assistant/src/vision/android_vision_image_picker.dart';
import 'package:edge_assistant/src/voice/android_speech_to_text_adapter.dart';
import 'package:edge_assistant/src/voice/fallback_speech_to_text_port.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/ui.dart';

class _ScriptedSttPort implements SpeechToTextPort {
  new({required this.events});

  final List<Result<Transcript>> events;
  int listenCount = 0;
  int stopCount = 0;

  @override
  Stream<Result<Transcript>> listen() {
    listenCount++;
    return Stream<Result<Transcript>>.fromIterable(events);
  }

  @override
  Future<Result<void>> stop() async {
    stopCount++;
    return const Success(null);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LocalCsvFileExporter', () {
    test('writes timestamped UTF-8 CSV file into exports directory', () async {
      final tempDir = await Directory.systemTemp.createTemp('ea_csv_export_');
      try {
        final exporter = LocalCsvFileExporter(
          directoryResolver: () async => tempDir,
          now: () => DateTime.utc(2026, 12, 14, 15, 30, 45),
        );

        final res = await exporter.save('id,use_case\n1,askQuestion\n');
        expect(res.isSuccess, isTrue);
        expect(
          res.valueOrNull,
          equals('edge_assistant_measurements_20261214_153045.csv'),
        );

        final written = File(
          '${tempDir.path}${Platform.pathSeparator}exports'
          '${Platform.pathSeparator}${res.valueOrNull}',
        );
        expect(written.existsSync(), isTrue);
        expect(
          await written.readAsString(),
          equals('id,use_case\n1,askQuestion\n'),
        );
      } finally {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      }
    });
  });

  group('NativeAndroidIntentLauncher', () {
    const channel = MethodChannel('com.edgeassistant.test/phone_action');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
    });

    test('serializes action, package, category, arguments & flags', () async {
      Map<Object?, Object?>? captured;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, equals('launch'));
        captured = call.arguments as Map<Object?, Object?>?;
        return null;
      });

      const launcher = NativeAndroidIntentLauncher(channel: channel);
      await launcher.launch(
        action: 'android.intent.action.SET_ALARM',
        package: 'com.google.android.deskclock',
        category: 'android.intent.category.DEFAULT',
        arguments: const {'android.intent.extra.alarm.HOUR': 7},
        flags: const [0x10000000],
      );

      expect(captured, isNotNull);
      expect(captured!['action'], equals('android.intent.action.SET_ALARM'));
      expect(captured!['package'], equals('com.google.android.deskclock'));
      expect(captured!['category'], equals('android.intent.category.DEFAULT'));
      expect(
        captured!['arguments'],
        equals(const {'android.intent.extra.alarm.HOUR': 7}),
      );
      expect(captured!['flags'], equals(const [0x10000000]));
    });
  });

  group('AndroidSpeechToTextAdapter & FallbackSpeechToTextPort', () {
    const methodChannel = MethodChannel('com.edgeassistant.test/android_stt');
    const eventChannel = EventChannel(
      'com.edgeassistant.test/android_stt_events',
    );
    const codec = StandardMethodCodec();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() {
      messenger
        ..setMockMethodCallHandler(methodChannel, null)
        ..setMockMethodCallHandler(
          MethodChannel(eventChannel.name),
          null,
        );
    });

    test('streams partial -> final transcripts over platform channels',
        () async {
      messenger
        ..setMockMethodCallHandler(methodChannel, (call) async {
          if (call.method == 'startListening') {
            unawaited(
              Future<void>.microtask(() async {
                await messenger.handlePlatformMessage(
                  eventChannel.name,
                  codec.encodeSuccessEnvelope(<String, Object>{
                    'text': 'ouvre',
                    'isFinal': false,
                    'confidence': 0.7,
                  }),
                  (_) {},
                );
                await messenger.handlePlatformMessage(
                  eventChannel.name,
                  codec.encodeSuccessEnvelope(<String, Object>{
                    'text': 'Ouvre WhatsApp',
                    'isFinal': true,
                    'confidence': 0.94,
                  }),
                  (_) {},
                );
              }),
            );
          }
          return null;
        })
        ..setMockMethodCallHandler(
          MethodChannel(eventChannel.name),
          (_) async => null,
        );

      final adapter = AndroidSpeechToTextAdapter(
        methodChannel: methodChannel,
        eventChannel: eventChannel,
      );
      final events = await adapter.listen().toList();
      expect(events, hasLength(2));
      expect(events.first.valueOrNull?.text, equals('ouvre'));
      expect(events.first.valueOrNull?.isFinal, isFalse);
      expect(events.last.valueOrNull?.text, equals('Ouvre WhatsApp'));
      expect(events.last.valueOrNull?.isFinal, isTrue);
      expect(events.last.valueOrNull?.confidence, closeTo(0.94, 0.001));
    });

    test('maps PERMISSION_DENIED and STT_UNAVAILABLE to typed Failures',
        () async {
      messenger
        ..setMockMethodCallHandler(
          MethodChannel(eventChannel.name),
          (_) async => null,
        )
        ..setMockMethodCallHandler(
          methodChannel,
          (_) async => throw PlatformException(
            code: 'PERMISSION_DENIED',
            message: 'Micro refusé',
          ),
        );
      final deniedAdapter = AndroidSpeechToTextAdapter(
        methodChannel: methodChannel,
        eventChannel: eventChannel,
      );
      final denied = await deniedAdapter.listen().toList();
      expect(denied.single.failureOrNull, isA<PermissionFailure>());

      messenger.setMockMethodCallHandler(
        methodChannel,
        (_) async => throw PlatformException(
          code: 'STT_UNAVAILABLE',
          message: 'Service absent',
        ),
      );
      final unavailableAdapter = AndroidSpeechToTextAdapter(
        methodChannel: methodChannel,
        eventChannel: eventChannel,
      );
      final unavailable = await unavailableAdapter.listen().toList();
      expect(unavailable.single.failureOrNull, isA<ModelNotReadyFailure>());
    });

    test('FallbackSpeechToTextPort delegates on ModelNotReadyFailure only',
        () async {
      // 1. Primary ready -> never touches fallback.
      final readyPrimary = _ScriptedSttPort(
        events: const [
          Success(Transcript(text: 'Vosk ok', isFinal: true)),
        ],
      );
      final unusedFallback = _ScriptedSttPort(
        events: const [
          Success(Transcript(text: 'Android ok', isFinal: true)),
        ],
      );
      final okComposite = FallbackSpeechToTextPort(
        primary: readyPrimary,
        fallback: unusedFallback,
      );
      final okRes = await okComposite.listen().toList();
      expect(okRes.single.valueOrNull?.text, equals('Vosk ok'));
      expect(unusedFallback.listenCount, equals(0));

      // 2. Primary ModelNotReadyFailure -> stops primary & streams fallback.
      final missingPrimary = _ScriptedSttPort(
        events: const [
          Err(ModelNotReadyFailure(message: 'Vosk absent')),
        ],
      );
      final readyFallback = _ScriptedSttPort(
        events: const [
          Success(Transcript(text: 'Android ok', isFinal: true)),
        ],
      );
      final fallbackComposite = FallbackSpeechToTextPort(
        primary: missingPrimary,
        fallback: readyFallback,
      );
      final fallbackRes = await fallbackComposite.listen().toList();
      expect(missingPrimary.stopCount, equals(1));
      expect(readyFallback.listenCount, equals(1));
      expect(fallbackRes.single.valueOrNull?.text, equals('Android ok'));

      // 3. Primary PermissionFailure -> does NOT mask error with fallback.
      final permPrimary = _ScriptedSttPort(
        events: const [
          Err(PermissionFailure(message: 'Micro refusé')),
        ],
      );
      final untouchedFallback = _ScriptedSttPort(
        events: const [
          Success(Transcript(text: 'Should not run', isFinal: true)),
        ],
      );
      final permComposite = FallbackSpeechToTextPort(
        primary: permPrimary,
        fallback: untouchedFallback,
      );
      final permRes = await permComposite.listen().toList();
      expect(permRes.single.failureOrNull, isA<PermissionFailure>());
      expect(untouchedFallback.listenCount, equals(0));
    });
  });

  group('AndroidVisionImagePicker', () {
    const channel = MethodChannel('com.edgeassistant.test/vision_image');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
    });

    test('forwards camera/gallery source and decodes JPEG payload', () async {
      String? receivedSource;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, equals('pickImage'));
        final args = call.arguments as Map<Object?, Object?>;
        receivedSource = args['source'] as String?;
        return <String, Object>{
          'bytes': Uint8List.fromList(const [0xFF, 0xD8, 0xFF, 0xD9]),
          'width': 320,
          'height': 240,
        };
      });

      const picker = AndroidVisionImagePicker(channel: channel);
      final res = await picker.pick(VisionImageSource.gallery);
      expect(receivedSource, equals('gallery'));
      expect(res.isSuccess, isTrue);
      final image = res.valueOrNull!;
      expect(image.width, equals(320));
      expect(image.height, equals(240));
      expect(image.bytes, hasLength(4));
    });

    test('returns Success(null) when user cancels capture', () async {
      messenger.setMockMethodCallHandler(channel, (_) async => null);

      const picker = AndroidVisionImagePicker(channel: channel);
      final res = await picker.pick(VisionImageSource.camera);
      expect(res.isSuccess, isTrue);
      expect(res.valueOrNull, isNull);
    });

    test('maps PlatformException to typed InferenceFailure', () async {
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => throw PlatformException(
          code: 'PICKER_UNAVAILABLE',
          message: 'Caméra absente',
        ),
      );

      const picker = AndroidVisionImagePicker(channel: channel);
      final res = await picker.pick(VisionImageSource.camera);
      expect(res.failureOrNull, isA<InferenceFailure>());
      expect(res.failureOrNull!.message, contains('Caméra absente'));
    });
  });

  group('Bootstrap persisted user config', () {
    testWidgets(
      'persists user settings across scope restarts on same SQLite DB',
      (tester) async {
        final db = EdgeAssistantDatabase.forTesting();
        try {
          final scope1 = await buildLocalEnginesEdgeAssistantScope(
            databaseOverride: db,
            localLlmOverride: FakeLlmPort(),
            speechToTextOverride: FakeSpeechToTextPort(),
            ttsOverride: FakeTextToSpeechPort(),
            visionPortOverride: FakeVisionPort(),
            deviceStateOverride: FakeDeviceStatePort(),
            remoteStoreOverride: FakeRemoteMeasurementStorePort(),
            preloadInBackground: false,
          );

          await tester.pumpWidget(scope1);
          await tester.pump(const Duration(milliseconds: 50));

          final container1 = ProviderScope.containerOf(
            tester.element(find.byType(EdgeAssistantApp)),
          );
          await container1
              .read(settingsControllerProvider.notifier)
              .setReduceMotion(enabled: true);
          await container1
              .read(settingsControllerProvider.notifier)
              .setThreads(3);
          await tester.pump(const Duration(milliseconds: 50));

          // Rebuild a fresh scope against the same SQLite DB.
          final scope2 = await buildLocalEnginesEdgeAssistantScope(
            databaseOverride: db,
            localLlmOverride: FakeLlmPort(),
            speechToTextOverride: FakeSpeechToTextPort(),
            ttsOverride: FakeTextToSpeechPort(),
            visionPortOverride: FakeVisionPort(),
            deviceStateOverride: FakeDeviceStatePort(),
            remoteStoreOverride: FakeRemoteMeasurementStorePort(),
            preloadInBackground: false,
          );
          await tester.pumpWidget(scope2);
          await tester.pump(const Duration(milliseconds: 50));
          await tester.pump();

          final container2 = ProviderScope.containerOf(
            tester.element(find.byType(EdgeAssistantApp)),
          );
          final restored = container2.read(configControllerProvider);
          expect(restored.reduceMotion, isTrue);
          expect(restored.llmThreads, equals(3));
        } finally {
          await db.close();
        }
      },
    );
  });
}
