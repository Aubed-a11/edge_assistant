import 'dart:typed_data';

import 'package:domain/domain.dart';
import 'package:domain/fakes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

class _FlakyPreloadLlmPort extends FakeLlmPort {
  new() : super(loaded: false);

  int preloadAttempts = 0;

  @override
  Future<Result<void>> preload() async {
    preloadAttempts++;
    if (preloadAttempts == 1) {
      return const Err(
        ModelNotReadyFailure(
          message: 'Modèle GGUF introuvable sur le stockage.',
        ),
      );
    }
    return await super.preload();
  }
}

Widget _wrapApp({
  required List<Override> overrides,
  Widget child = const EdgeAssistantShell(),
}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: eaTheme(),
      locale: const Locale('fr'),
      supportedLocales: EaLocalizations.supportedLocales,
      localizationsDelegates: EaLocalizations.localizationsDelegates,
      home: child,
    ),
  );
}

List<Override> _baseOverrides({
  LlmPort? localLlm,
  LlmPort? cloudLlm,
  VisionPort? visionPort,
  CsvFileExporter? csvFileExporter,
  VisionImagePicker? visionImagePicker,
  bool isDemoVisionPort = false,
  Config? initialConfig,
}) {
  final outbox = FakeOutboxPort();
  final metrics = FakeMetricsPort(outbox: outbox);
  final config = FakeConfigPort(
    initialConfig: initialConfig ?? const Config(),
  );
  return [
    localLlmPortProvider.overrideWithValue(localLlm ?? FakeLlmPort()),
    cloudLlmPortProvider.overrideWithValue(cloudLlm),
    speechToTextPortProvider.overrideWithValue(FakeSpeechToTextPort()),
    intentClassifierPortProvider.overrideWithValue(FakeIntentClassifierPort()),
    phoneActionPortProvider.overrideWithValue(FakePhoneActionPort()),
    textToSpeechPortProvider.overrideWithValue(FakeTextToSpeechPort()),
    visionPortProvider.overrideWithValue(visionPort ?? FakeVisionPort()),
    isDemoVisionPortProvider.overrideWithValue(isDemoVisionPort),
    metricsPortProvider.overrideWithValue(metrics),
    outboxPortProvider.overrideWithValue(outbox),
    remoteStorePortProvider.overrideWithValue(FakeRemoteMeasurementStorePort()),
    deviceStatePortProvider.overrideWithValue(FakeDeviceStatePort()),
    configPortProvider.overrideWithValue(config),
    configUpdaterProvider.overrideWithValue((next) async {
      config.config = next;
    }),
    if (csvFileExporter != null)
      csvFileExporterProvider.overrideWithValue(csvFileExporter),
    if (visionImagePicker != null)
      visionImagePickerProvider.overrideWithValue(visionImagePicker),
  ];
}

// Minimal valid 1x1 transparent PNG (67 bytes) for Image.memory widget tests.
final Uint8List _validPng1x1 = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

void main() {
  group('Assistant stabilization features', () {
    testWidgets('shows preload failure with Réessayer button and recovers', (
      tester,
    ) async {
      final flakyLlm = _FlakyPreloadLlmPort();

      await tester.pumpWidget(
        _wrapApp(
          overrides: _baseOverrides(
            localLlm: flakyLlm,
            initialConfig: const Config(reduceMotion: true),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump();

      expect(
        find.text('Modèle GGUF introuvable sur le stockage.'),
        findsOneWidget,
      );
      expect(find.text('Réessayer'), findsOneWidget);
      expect(flakyLlm.preloadAttempts, equals(1));

      await tester.tap(find.text('Réessayer'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump();

      expect(flakyLlm.preloadAttempts, equals(2));
      expect(flakyLlm.isLoaded, isTrue);
      expect(find.text('Réessayer'), findsNothing);
    });

    testWidgets('clears conversation entries and returns to empty greeting', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapApp(
          overrides: _baseOverrides(
            initialConfig: const Config(reduceMotion: true),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      await tester.tap(find.text("C'est quoi l'edge ?"));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump();

      final clearBtn = find.bySemanticsLabel('Effacer la conversation');
      expect(clearBtn, findsOneWidget);
      expect(find.text('Bonjour'), findsNothing);

      await tester.tap(clearBtn);
      await tester.pump(const Duration(milliseconds: 50));

      expect(clearBtn, findsNothing);
      expect(find.text('Bonjour'), findsOneWidget);
    });
  });

  group('Settings CSV file export feature', () {
    testWidgets('writes CSV via csvFileExporterProvider and displays filename',
        (tester) async {
      String? savedCsv;

      await tester.pumpWidget(
        _wrapApp(
          overrides: _baseOverrides(
            csvFileExporter: (csv) async {
              savedCsv = csv;
              return const Success('edge_assistant_measurements_test.csv');
            },
          ),
          child: const Scaffold(body: SettingsSheet()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Exporter CSV'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump();

      expect(savedCsv, isNotNull);
      expect(
        find.textContaining('edge_assistant_measurements_test.csv'),
        findsOneWidget,
      );
    });
  });

  group('Vision native picker feature', () {
    testWidgets('exposes Galerie button, handles cancel and classifies picked '
        'image', (tester) async {
      final requestedSources = <VisionImageSource>[];
      var shouldCancel = true;

      await tester.pumpWidget(
        _wrapApp(
          overrides: _baseOverrides(
            visionImagePicker: (source) async {
              requestedSources.add(source);
              if (shouldCancel) {
                return const Success<ImageBytes?>(null);
              }
              return Success<ImageBytes?>(
                ImageBytes(
                  bytes: _validPng1x1,
                  width: 320,
                  height: 240,
                ),
              );
            },
          ),
          child: const Scaffold(body: VisionScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Classifier une photo'), findsOneWidget);
      expect(find.text('Galerie'), findsOneWidget);

      // Cancel camera capture -> no error shown, stays in empty state.
      await tester.tap(find.text('Classifier une photo'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(requestedSources, equals([VisionImageSource.camera]));
      expect(find.text("Classification d'images"), findsOneWidget);

      // Pick from gallery -> classifies returned bytes cleanly.
      shouldCancel = false;
      await tester.tap(find.text('Galerie'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump();
      expect(
        requestedSources,
        equals([VisionImageSource.camera, VisionImageSource.gallery]),
      );
      expect(find.text('ordinateur portable'), findsOneWidget);
    });

    testWidgets(
      'displays demo notice on VisionScreen & cloud status in SettingsSheet',
      (tester) async {
        await tester.pumpWidget(
          _wrapApp(
            overrides: _baseOverrides(isDemoVisionPort: true),
            child: const Scaffold(body: VisionScreen()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(
          find.text(
            'Mode démonstration : branchez packages/engine_tflite '
            'pour la classification réelle.',
          ),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          _wrapApp(
            overrides: _baseOverrides(),
            child: const Scaffold(body: SettingsSheet()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          find.text('Proxy cloud : non configuré (config/dev.json)'),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          _wrapApp(
            overrides: _baseOverrides(cloudLlm: FakeLlmPort()),
            child: const Scaffold(body: SettingsSheet()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.text('Proxy cloud : configuré'), findsOneWidget);
      },
    );
  });
}
