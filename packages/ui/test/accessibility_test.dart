import 'dart:math' as math;

import 'package:domain/domain.dart';
import 'package:domain/fakes.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

double _linearizeChannel(double c) =>
    c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double _relativeLuminance(Color color) {
  final r = _linearizeChannel(color.r);
  final g = _linearizeChannel(color.g);
  final b = _linearizeChannel(color.b);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double _contrastRatio(Color fg, Color bg) {
  final composite = fg.a < 1 ? Color.alphaBlend(fg, bg) : fg;
  final l1 = _relativeLuminance(composite);
  final l2 = _relativeLuminance(bg);
  final bright = math.max(l1, l2);
  final dark = math.min(l1, l2);
  return (bright + 0.05) / (dark + 0.05);
}

Color _flatten(Color surface, Color backdrop) =>
    surface.a < 1 ? Color.alphaBlend(surface, backdrop) : surface;

ProviderScope _buildAccessibleScope({
  required Widget child,
  required Config config,
  DeviceState? initialDeviceState,
  TextScaler? textScaler,
  bool disableAnimations = false,
  bool accessibleNavigation = false,
}) {
  final outbox = FakeOutboxPort();
  return ProviderScope(
    overrides: [
      localLlmPortProvider.overrideWithValue(
        FakeLlmPort(tokens: const ['Réponse ', 'accessible.']),
      ),
      speechToTextPortProvider.overrideWithValue(FakeSpeechToTextPort()),
      intentClassifierPortProvider.overrideWithValue(
        FakeIntentClassifierPort(),
      ),
      phoneActionPortProvider.overrideWithValue(FakePhoneActionPort()),
      textToSpeechPortProvider.overrideWithValue(FakeTextToSpeechPort()),
      visionPortProvider.overrideWithValue(FakeVisionPort()),
      metricsPortProvider.overrideWithValue(FakeMetricsPort(outbox: outbox)),
      outboxPortProvider.overrideWithValue(outbox),
      remoteStorePortProvider.overrideWithValue(
        FakeRemoteMeasurementStorePort(),
      ),
      deviceStatePortProvider.overrideWithValue(
        FakeDeviceStatePort(
          initialState: initialDeviceState ??
              const DeviceState(
                network: NetworkType.wifi,
                thermal: ThermalState.normal,
                freeRamMb: 4096,
              ),
        ),
      ),
      configPortProvider.overrideWithValue(
        FakeConfigPort(initialConfig: config),
      ),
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
            disableAnimations: disableAnimations || mq.disableAnimations,
            accessibleNavigation:
                accessibleNavigation || mq.accessibleNavigation,
          ),
          child: widget ?? const SizedBox.shrink(),
        );
      },
      home: child,
    ),
  );
}

void main() {
  group('Accessibility & Design Budget (I6)', () {
    test('all EaColors text/badge pairs satisfy WCAG 2.1 AA contrast >= 4.5',
        () {
      final surfaceGlass = _flatten(EaColors.surfaceGlass, EaColors.bgBase);
      final pairs = <(String, Color, Color)>[
        ('textPrimary on bgBase', EaColors.textPrimary, EaColors.bgBase),
        (
          'textSecondary on bgBase',
          EaColors.textSecondary,
          EaColors.bgBase,
        ),
        (
          'textPrimary on surfaceRaised',
          EaColors.textPrimary,
          EaColors.surfaceRaised,
        ),
        (
          'textSecondary on surfaceRaised',
          EaColors.textSecondary,
          EaColors.surfaceRaised,
        ),
        (
          'textTertiary on surfaceRaised',
          EaColors.textTertiary,
          EaColors.surfaceRaised,
        ),
        ('textPrimary on surfaceGlass', EaColors.textPrimary, surfaceGlass),
        (
          'textSecondary on surfaceGlass',
          EaColors.textSecondary,
          surfaceGlass,
        ),
        (
          'brandText on surfaceRaised',
          EaColors.brandText,
          EaColors.surfaceRaised,
        ),
        (
          'onBrandContainer on brandContainer',
          EaColors.onBrandContainer,
          EaColors.brandContainer,
        ),
        (
          'onInverse on surfaceInverse',
          EaColors.onInverse,
          EaColors.surfaceInverse,
        ),
        (
          'provenanceLocal on container',
          EaColors.provenanceLocal,
          EaColors.provenanceLocalContainer,
        ),
        (
          'provenanceCloud on container',
          EaColors.provenanceCloud,
          EaColors.provenanceCloudContainer,
        ),
        (
          'privacyProtected on container',
          EaColors.privacyProtected,
          EaColors.privacyProtectedContainer,
        ),
        (
          'modeTest on container',
          EaColors.modeTest,
          EaColors.modeTestContainer,
        ),
        (
          'success on container',
          EaColors.success,
          EaColors.successContainer,
        ),
        ('error on container', EaColors.error, EaColors.errorContainer),
        (
          'thermalWarm on container',
          EaColors.thermalWarm,
          EaColors.thermalWarmContainer,
        ),
        (
          'thermalHot on container',
          EaColors.thermalHot,
          EaColors.thermalHotContainer,
        ),
      ];

      for (final (label, fg, bg) in pairs) {
        final ratio = _contrastRatio(fg, bg);
        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason: '$label contrast ${ratio.toStringAsFixed(2)}:1 < 4.5:1',
        );
      }
    });

    test('voice orb respects PowerVR dot and FPS design budgets', () {
      expect(EaSize.orbDotCount, lessThanOrEqualTo(64));
      expect(EaMotion.fpsGenerating, lessThanOrEqualTo(30));
      expect(EaMotion.fpsTest, equals(0));
      expect(EaSize.touch, greaterThanOrEqualTo(48));
    });

    testWidgets(
      'interactive controls expose >= 48 dp touch targets and semantic labels',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _buildAccessibleScope(
              config: const Config(reduceMotion: true),
              child: const EdgeAssistantShell(),
            ),
          );
          await tester.pump();

          // StatusStrip settings button >= 48 dp with French semantic label.
          final settingsBtn = find.byTooltip('Ouvrir les réglages');
          expect(settingsBtn, findsOneWidget);
          final settingsSize = tester.getSize(settingsBtn);
          expect(settingsSize.width, greaterThanOrEqualTo(48));

          // Voice orb >= 48 dp with button semantics.
          final orbFinder = find.byType(EaVoiceOrb);
          expect(tester.getSize(orbFinder).width, greaterThanOrEqualTo(48));
          expect(tester.getSize(orbFinder).height, greaterThanOrEqualTo(48));
          final orbSemFinder =
              find.bySemanticsLabel('Appuyez pour parler').first;
          final orbSem = tester.getSemantics(orbSemFinder);
          expect(orbSem.label, contains('Appuyez pour parler'));
          expect(
            orbSem.getSemanticsData().hasAction(SemanticsAction.tap),
            isTrue,
          );

          // Quick prompt chips have >= 48 dp touch height.
          final quickPrompt = find.text("C'est quoi l'edge ?");
          expect(
            tester.getSize(
              find.ancestor(of: quickPrompt, matching: find.byType(InkWell)),
            ).height,
            greaterThanOrEqualTo(48),
          );

          // Trigger an assistant response & check "Pourquoi local ?" target.
          await tester.enterText(
            find.byType(TextField),
            "C'est quoi l'edge ?",
          );
          await tester.tap(find.byIcon(Symbols.send_rounded));
          await tester.pumpAndSettle();

          final whyFinder = find.text('Pourquoi local ?');
          expect(whyFinder, findsOneWidget);
          expect(
            tester.getSize(
              find.ancestor(of: whyFinder, matching: find.byType(InkWell)),
            ).height,
            greaterThanOrEqualTo(48),
          );
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'renders cleanly at 1.5x text scale on 360x806 dp across '
      'Assistant, Vision, WhyLocalSheet & SettingsSheet',
      (tester) async {
        tester.view.physicalSize = const Size(360, 806);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final flutterErrors = <String>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          flutterErrors.add(details.toString());
        };
        try {
          await tester.pumpWidget(
            _buildAccessibleScope(
              config: const Config(),
              textScaler: const TextScaler.linear(1.5),
              disableAnimations: true,
              accessibleNavigation: true,
              child: const EdgeAssistantShell(),
            ),
          );
          await tester.pumpAndSettle();
          expect(flutterErrors, isEmpty, reason: flutterErrors.join('\n'));

          await tester.enterText(
            find.byType(TextField),
            "C'est quoi l'edge ?",
          );
          await tester.tap(find.byIcon(Symbols.send_rounded));
          await tester.pumpAndSettle();
          expect(flutterErrors, isEmpty, reason: flutterErrors.join('\n'));

          await tester.tap(find.text('Pourquoi local ?'));
          await tester.pumpAndSettle();
          expect(find.text('Trace du routeur'), findsOneWidget);
          expect(flutterErrors, isEmpty, reason: flutterErrors.join('\n'));

          Navigator.of(tester.element(find.byType(WhyLocalSheet))).pop();
          await tester.pumpAndSettle();

          await tester.tap(find.byTooltip('Ouvrir les réglages').last);
          await tester.pumpAndSettle();
          expect(find.text('Réglages'), findsOneWidget);
          expect(flutterErrors, isEmpty, reason: flutterErrors.join('\n'));

          Navigator.of(tester.element(find.byType(SettingsSheet))).pop();
          await tester.pumpAndSettle();

          await tester.tap(find.text('Vision'));
          await tester.pumpAndSettle();
          expect(flutterErrors, isEmpty, reason: flutterErrors.join('\n'));

          await tester.tap(find.text('Classifier une photo'));
          await tester.pumpAndSettle();
          expect(flutterErrors, isEmpty, reason: flutterErrors.join('\n'));
        } finally {
          FlutterError.onError = prevOnError;
        }
      },
    );
  });
}
