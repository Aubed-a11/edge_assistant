import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

void main() {
  Widget wrap(Widget child, {bool disableAnimations = false}) {
    return MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: MaterialApp(
        theme: eaTheme(),
        locale: const Locale('fr'),
        supportedLocales: EaLocalizations.supportedLocales,
        localizationsDelegates: EaLocalizations.localizationsDelegates,
        home: Scaffold(body: child),
      ),
    );
  }

  group('Ea* design system components', () {
    testWidgets('EaHaloBackground & EaGlassCard render without BackdropFilter',
        (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        wrap(
          EaHaloBackground(
            child: Center(
              child: EaGlassCard(
                onTap: () => tapped = true,
                child: const Text('Carte verre'),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('Carte verre'), findsOneWidget);
      await tester.tap(find.text('Carte verre'));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets('all semantic badges display icon + label', (tester) async {
      await tester.pumpWidget(
        wrap(
          const SingleChildScrollView(
            child: Wrap(
              children: [
                EaProvenanceBadge(provenance: Provenance.local, latencyMs: 120),
                EaProvenanceBadge(
                  provenance: Provenance.cloud,
                  latencyMs: 2400,
                ),
                EaProvenanceBadge(provenance: Provenance.fallback),
                EaPrivacyBadge(),
                EaThermalBadge(thermal: ThermalState.normal),
                EaThermalBadge(thermal: ThermalState.warm),
                EaThermalBadge(thermal: ThermalState.hot),
                EaNetworkBadge(network: NetworkType.wifi),
                EaNetworkBadge(network: NetworkType.cellular),
                EaNetworkBadge(network: NetworkType.offline),
                EaModeBadge(mode: AppMode.normal),
                EaModeBadge(mode: AppMode.test),
                EaStatusBadge(kind: EaStatusKind.success, label: 'OK'),
                EaStatusBadge(kind: EaStatusKind.warning, label: 'Attention'),
                EaStatusBadge(kind: EaStatusKind.error, label: 'Erreur'),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Local'), findsOneWidget);
      expect(find.text('Cloud'), findsOneWidget);
      expect(find.text('Repli local'), findsOneWidget);
      expect(find.text('Gardé en local'), findsOneWidget);
      expect(find.text('Tiède'), findsOneWidget);
      expect(find.text('Chaud'), findsOneWidget);
      expect(find.text('Hors ligne'), findsOneWidget);
      expect(find.text('Test'), findsOneWidget);
      expect(find.text('OK'), findsOneWidget);
      expect(find.text('Attention'), findsOneWidget);
      expect(find.text('Erreur'), findsOneWidget);
    });

    testWidgets('EaStatusStrip, EaPillButton, EaIconTile, EaMetricsRow',
        (tester) async {
      var settingsOpened = false;
      var primaryTapped = false;
      var tileTapped = false;

      await tester.pumpWidget(
        wrap(
          Column(
            children: [
              EaStatusStrip(
                deviceState: const DeviceState(
                  network: NetworkType.wifi,
                  thermal: ThermalState.warm,
                  freeRamMb: 4096,
                ),
                mode: AppMode.test,
                pendingSyncCount: 3,
                onOpenSettings: () => settingsOpened = true,
              ),
              EaPillButton(
                label: 'Parler',
                icon: Symbols.mic_rounded,
                onPressed: () => primaryTapped = true,
              ),
              const EaPillButton(
                label: 'Annuler',
                variant: EaPillButtonVariant.secondary,
                onPressed: null,
              ),
              EaIconTile(
                icon: Symbols.wifi_rounded,
                focused: true,
                semanticLabel: 'Wi-Fi',
                onTap: () => tileTapped = true,
              ),
              const EaMetricsRow(
                firstTokenMs: 240,
                tokensPerSecond: 5.7,
                totalMs: 2400,
                serverDurationMs: 42,
              ),
            ],
          ),
        ),
      );

      expect(find.text('3 en attente'), findsOneWidget);
      expect(find.text('1er mot'), findsOneWidget);
      expect(find.text('5,7\u202Ft/s'), findsOneWidget);

      await tester.tap(find.byTooltip('Ouvrir les réglages'));
      await tester.tap(find.text('Parler'));
      await tester.tap(find.byType(EaIconTile));
      await tester.pump();

      expect(settingsOpened, isTrue);
      expect(primaryTapped, isTrue);
      expect(tileTapped, isTrue);
    });

    testWidgets('EaIllustration renders curated asset with cacheWidth 192',
        (tester) async {
      await tester.pumpWidget(
        wrap(
          const EaIllustration(
            asset: EaIllustrationAsset.vision,
            title: 'Vision',
            subtitle: 'Sous-titre',
            size: EaSize.illustrationS,
          ),
        ),
      );

      expect(find.text('Vision'), findsOneWidget);
      expect(find.text('Sous-titre'), findsOneWidget);
      final image = tester.widget<Image>(find.byType(Image));
      expect(image.width, equals(EaSize.illustrationS));
      expect(EaIllustrationAsset.values, hasLength(11));
    });

    testWidgets('EaVoiceOrb stays static in testMode, error, and reduceMotion',
        (tester) async {
      await tester.pumpWidget(
        wrap(
          const EaVoiceOrb(phase: EaOrbPhase.testMode),
        ),
      );
      expect(tester.binding.transientCallbackCount, equals(0));
      expect(find.text('Mode test · sphère statique'), findsOneWidget);

      await tester.pumpWidget(
        wrap(
          const EaVoiceOrb(
            phase: EaOrbPhase.idle,
            reduceMotion: true,
          ),
        ),
      );
      expect(tester.binding.transientCallbackCount, equals(0));

      await tester.pumpWidget(
        wrap(
          const EaVoiceOrb(phase: EaOrbPhase.idle),
          disableAnimations: true,
        ),
      );
      expect(tester.binding.transientCallbackCount, equals(0));

      await tester.pumpWidget(
        wrap(
          const EaVoiceOrb(phase: EaOrbPhase.error),
        ),
      );
      expect(tester.binding.transientCallbackCount, equals(0));
      expect(find.text('Erreur — appuyez pour réessayer'), findsOneWidget);

      var tapped = false;
      await tester.pumpWidget(
        wrap(
          EaVoiceOrb(
            phase: EaOrbPhase.generating,
            provenance: Provenance.cloud,
            onTap: () => tapped = true,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 40));
      await tester.tap(find.byType(InkResponse));
      expect(tapped, isTrue);
    });

    testWidgets('EaBottomNav renders strictly 2 tabs (Assistant & Vision)',
        (tester) async {
      var selected = EaNavTab.assistant;
      await tester.pumpWidget(
        wrap(
          StatefulBuilder(
            builder: (_, setState) => EaBottomNav(
              activeTab: selected,
              onSelectTab: (tab) => setState(() => selected = tab),
            ),
          ),
        ),
      );

      expect(find.text('Assistant'), findsOneWidget);
      expect(find.text('Vision'), findsOneWidget);
      await tester.tap(find.text('Vision'));
      await tester.pump();
      expect(selected, equals(EaNavTab.vision));
    });
  });
}
