import 'package:domain/domain.dart';
import 'package:domain/fakes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

ProviderScope _buildResponsiveScope({
  required DeviceState deviceState,
  LlmPort? localLlm,
  TextScaler? textScaler,
  EdgeInsets? viewInsets,
  bool isDemoVisionPort = true,
}) {
  final outbox = FakeOutboxPort();
  final config = FakeConfigPort(
    initialConfig: const Config(reduceMotion: true),
  );
  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      localLlmPortProvider.overrideWithValue(
        localLlm ??
            FakeLlmPort(
              tokens: const ['Réponse ', 'adaptative ', 'complète.'],
            ),
      ),
      speechToTextPortProvider.overrideWithValue(FakeSpeechToTextPort()),
      intentClassifierPortProvider.overrideWithValue(
        FakeIntentClassifierPort(),
      ),
      phoneActionPortProvider.overrideWithValue(FakePhoneActionPort()),
      textToSpeechPortProvider.overrideWithValue(FakeTextToSpeechPort()),
      visionPortProvider.overrideWithValue(FakeVisionPort()),
      isDemoVisionPortProvider.overrideWithValue(isDemoVisionPort),
      metricsPortProvider.overrideWithValue(FakeMetricsPort(outbox: outbox)),
      outboxPortProvider.overrideWithValue(outbox),
      remoteStorePortProvider.overrideWithValue(
        FakeRemoteMeasurementStorePort(),
      ),
      deviceStatePortProvider.overrideWithValue(
        FakeDeviceStatePort(initialState: deviceState),
      ),
      configPortProvider.overrideWithValue(config),
      configUpdaterProvider.overrideWithValue((next) async {
        config.config = next;
      }),
      demoDeviceStateUpdaterProvider.overrideWithValue((_) async {}),
    ],
    child: MaterialApp(
      theme: eaTheme(),
      locale: const Locale('fr'),
      supportedLocales: EaLocalizations.supportedLocales,
      localizationsDelegates: EaLocalizations.localizationsDelegates,
      builder: (context, widget) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: textScaler ?? mq.textScaler,
            viewInsets: viewInsets ?? mq.viewInsets,
            disableAnimations: true,
          ),
          child: widget ?? const SizedBox.shrink(),
        );
      },
      home: const EdgeAssistantShell(),
    ),
  );
}

Future<void> _exerciseAllFlows(
  WidgetTester tester, {
  required Size size,
  required List<String> errors,
  TextScaler? textScaler,
  EdgeInsets? viewInsets,
  DeviceState deviceState = const DeviceState(
    network: NetworkType.offline,
    thermal: ThermalState.normal,
    freeRamMb: 4096,
  ),
  LlmPort? localLlm,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    _buildResponsiveScope(
      deviceState: deviceState,
      localLlm: localLlm,
      textScaler: textScaler,
      viewInsets: viewInsets,
    ),
  );
  await tester.pumpAndSettle();
  expect(
    errors,
    isEmpty,
    reason: 'Initial render ($size): ${errors.join('\n')}',
  );

  await tester.enterText(find.byType(TextField), "C'est quoi l'edge ?");
  await tester.tap(find.byIcon(Symbols.send_rounded));
  await tester.pumpAndSettle();
  expect(
    errors,
    isEmpty,
    reason: 'Assistant reply ($size): ${errors.join('\n')}',
  );

  final whyFinder = find.text('Pourquoi local ?');
  await tester.scrollUntilVisible(
    whyFinder,
    80,
    scrollable: find.descendant(
      of: find.byType(ListView),
      matching: find.byType(Scrollable),
    ),
  );
  await tester.ensureVisible(whyFinder);
  await tester.pumpAndSettle();
  await tester.tap(whyFinder);
  await tester.pumpAndSettle();
  expect(find.byType(WhyLocalSheet), findsOneWidget);
  expect(
    errors,
    isEmpty,
    reason: 'WhyLocalSheet ($size): ${errors.join('\n')}',
  );

  Navigator.of(tester.element(find.byType(WhyLocalSheet))).pop();
  await tester.pumpAndSettle();

  await tester.tap(find.byTooltip('Ouvrir les réglages').first);
  await tester.pumpAndSettle();
  expect(find.byType(SettingsSheet), findsOneWidget);
  expect(
    errors,
    isEmpty,
    reason: 'SettingsSheet ($size): ${errors.join('\n')}',
  );

  Navigator.of(tester.element(find.byType(SettingsSheet))).pop();
  await tester.pumpAndSettle();

  await tester.tap(find.text('Vision'));
  await tester.pumpAndSettle();
  expect(errors, isEmpty, reason: 'Vision tab ($size): ${errors.join('\n')}');

  await tester.tap(find.text('Classifier une photo'));
  await tester.pumpAndSettle();
  expect(
    errors,
    isEmpty,
    reason: 'Vision result ($size): ${errors.join('\n')}',
  );
}

void main() {
  group('Responsive Multi-Viewport Layouts', () {
    testWidgets(
      'narrow phone 320x568 renders cleanly at 1.0x and 1.5x text scale',
      (tester) async {
        final errors = <String>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details.toString());
        try {
          await _exerciseAllFlows(
            tester,
            size: const Size(320, 568),
            textScaler: TextScaler.noScaling,
            errors: errors,
          );
          await _exerciseAllFlows(
            tester,
            size: const Size(320, 568),
            textScaler: const TextScaler.linear(1.5),
            localLlm: FakeLlmPort(loaded: false),
            errors: errors,
          );
        } finally {
          FlutterError.onError = prevOnError;
        }
      },
    );

    testWidgets(
      'compact portrait phone 360x640 renders cleanly at 1.5x text scale',
      (tester) async {
        final errors = <String>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details.toString());
        try {
          await _exerciseAllFlows(
            tester,
            size: const Size(360, 640),
            textScaler: const TextScaler.linear(1.5),
            localLlm: FakeLlmPort(loaded: false),
            errors: errors,
          );
        } finally {
          FlutterError.onError = prevOnError;
        }
      },
    );

    testWidgets(
      'Tecno Spark 10 360x806 with virtual keyboard collapses orb and keeps '
      'inline 48dp voice trigger',
      (tester) async {
        tester.view.physicalSize = const Size(360, 806);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final errors = <String>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details.toString());
        try {
          await tester.pumpWidget(
            _buildResponsiveScope(
              deviceState: const DeviceState(
                network: NetworkType.offline,
                thermal: ThermalState.normal,
                freeRamMb: 4096,
              ),
              localLlm: FakeLlmPort(loaded: false),
              viewInsets: const EdgeInsets.only(bottom: 300),
            ),
          );
          await tester.pumpAndSettle();

          expect(errors, isEmpty, reason: errors.join('\n'));
          expect(find.byType(EaVoiceOrb), findsNothing);
          final micFinder = find.bySemanticsLabel('Parler');
          expect(micFinder, findsOneWidget);
          final micSize = tester.getSize(micFinder);
          expect(micSize.width, greaterThanOrEqualTo(EaSize.touch));
          expect(micSize.height, greaterThanOrEqualTo(EaSize.touch));
        } finally {
          FlutterError.onError = prevOnError;
        }
      },
    );

    testWidgets(
      'landscape phone 806x360 uses two-column split with zero overflow',
      (tester) async {
        final errors = <String>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details.toString());
        try {
          tester.view.physicalSize = const Size(806, 360);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(
            _buildResponsiveScope(
              deviceState: const DeviceState(
                network: NetworkType.wifi,
                thermal: ThermalState.normal,
                freeRamMb: 4096,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(errors, isEmpty, reason: errors.join('\n'));

          // Verify two-column horizontal placement on AssistantScreen.
          final orbRect = tester.getRect(find.byType(EaVoiceOrb));
          final inputRect = tester.getRect(find.byType(TextField));
          expect(orbRect.left, greaterThan(inputRect.right));

          await _exerciseAllFlows(
            tester,
            size: const Size(806, 360),
            errors: errors,
          );
        } finally {
          FlutterError.onError = prevOnError;
        }
      },
    );

    testWidgets(
      'compact landscape 640x360 with keyboard open renders without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(640, 360);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final errors = <String>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details.toString());
        try {
          await tester.pumpWidget(
            _buildResponsiveScope(
              deviceState: const DeviceState(
                network: NetworkType.offline,
                thermal: ThermalState.normal,
                freeRamMb: 4096,
              ),
              localLlm: FakeLlmPort(loaded: false),
              viewInsets: const EdgeInsets.only(bottom: 160),
            ),
          );
          await tester.pumpAndSettle();

          expect(errors, isEmpty, reason: errors.join('\n'));
          expect(find.byType(TextField), findsOneWidget);
          expect(find.byType(EaVoiceOrb), findsNothing);
        } finally {
          FlutterError.onError = prevOnError;
        }
      },
    );

    testWidgets(
      'wide tablet 840x1024 at 2.0x text scale caps content width cleanly',
      (tester) async {
        final errors = <String>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details.toString());
        try {
          await _exerciseAllFlows(
            tester,
            size: const Size(840, 1024),
            textScaler: const TextScaler.linear(2),
            errors: errors,
          );

          // Check content width is capped at EaSize.contentMaxWidth (640 dp).
          final statusRect = tester.getRect(find.byType(EaStatusStrip).last);
          expect(statusRect.width, lessThanOrEqualTo(EaSize.contentMaxWidth));
        } finally {
          FlutterError.onError = prevOnError;
        }
      },
    );
  });
}
