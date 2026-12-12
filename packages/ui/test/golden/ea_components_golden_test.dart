import 'dart:io';

import 'package:domain/domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

Future<void> _loadBundledFont(String family, List<String> paths) async {
  final loader = FontLoader('packages/ui/$family');
  for (final path in paths) {
    final bytes = File(path).readAsBytesSync();
    loader.addFont(Future<ByteData>.syncValue(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadBundledFont('Outfit', const [
      'assets/fonts/Outfit-Light.ttf',
      'assets/fonts/Outfit-Regular.ttf',
      'assets/fonts/Outfit-Medium.ttf',
      'assets/fonts/Outfit-SemiBold.ttf',
    ]);
    await _loadBundledFont('JetBrainsMono', const [
      'assets/fonts/JetBrainsMono-Regular.ttf',
      'assets/fonts/JetBrainsMono-Medium.ttf',
    ]);
  });

  testWidgets('Ea* components foundation board golden (360x806 dp)',
      (tester) async {
    tester.view.physicalSize = const Size(
      EaSize.frameWidth,
      EaSize.frameHeight,
    );
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: eaTheme(),
        locale: const Locale('fr'),
        supportedLocales: EaLocalizations.supportedLocales,
        localizationsDelegates: EaLocalizations.localizationsDelegates,
        home: Scaffold(
          body: EaHaloBackground(
            child: Padding(
              padding: const EdgeInsets.all(EaSpace.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EaStatusStrip(
                    deviceState: const DeviceState(
                      network: NetworkType.wifi,
                      thermal: ThermalState.normal,
                      freeRamMb: 4096,
                    ),
                    mode: AppMode.test,
                    pendingSyncCount: 3,
                    onOpenSettings: () {},
                  ),
                  const SizedBox(height: EaSpace.s3),
                  EaGlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "L'edge computing exécute l'IA sur l'appareil.",
                          style: eaTextTheme.bodyLarge,
                        ),
                        const SizedBox(height: EaSpace.s3),
                        const Wrap(
                          spacing: EaSpace.s2,
                          runSpacing: EaSpace.s2,
                          children: [
                            EaProvenanceBadge(
                              provenance: Provenance.local,
                              latencyMs: 240,
                            ),
                            EaProvenanceBadge(
                              provenance: Provenance.cloud,
                              latencyMs: 1850,
                            ),
                            EaPrivacyBadge(),
                            EaThermalBadge(thermal: ThermalState.warm),
                            EaThermalBadge(thermal: ThermalState.hot),
                            EaNetworkBadge(network: NetworkType.offline),
                            EaModeBadge(mode: AppMode.test),
                          ],
                        ),
                        const SizedBox(height: EaSpace.s3),
                        const EaMetricsRow(
                          firstTokenMs: 240,
                          tokensPerSecond: 5.7,
                          totalMs: 2412,
                          serverDurationMs: 42,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: EaSpace.s3),
                  Row(
                    children: [
                      EaPillButton(
                        label: 'Parler',
                        icon: Symbols.mic_rounded,
                        onPressed: () {},
                      ),
                      const SizedBox(width: EaSpace.s2),
                      EaPillButton(
                        label: 'Annuler',
                        variant: EaPillButtonVariant.secondary,
                        onPressed: () {},
                      ),
                      const SizedBox(width: EaSpace.s2),
                      const EaIconTile(
                        icon: Symbols.wifi_rounded,
                        focused: true,
                      ),
                    ],
                  ),
                  const Spacer(),
                  const Center(
                    child: EaVoiceOrb(phase: EaOrbPhase.testMode),
                  ),
                  const SizedBox(height: EaSpace.s3),
                ],
              ),
            ),
          ),
          bottomNavigationBar: EaBottomNav(
            activeTab: EaNavTab.assistant,
            onSelectTab: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('ea_components_board.png'),
    );
  });
}
