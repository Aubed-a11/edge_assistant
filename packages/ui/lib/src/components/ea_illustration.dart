/// Curated 3D WebP 192 px illustrations decoded at target display size.
library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/src/theme/ea_theme.dart';

/// Allowed 3D illustration assets from `design/` (11 WebP files).
enum EaIllustrationAsset {
  /// Hardware profile detection (`profil-materiel.webp`).
  profilMateriel('assets/illustrations/profil-materiel.webp'),

  /// Privacy protection (`confidentialite.webp`).
  confidentialite('assets/illustrations/confidentialite.webp'),

  /// AI model card (`modele-ia.webp`).
  modeleIa('assets/illustrations/modele-ia.webp'),

  /// Model download (`telechargement.webp`).
  telechargement('assets/illustrations/telechargement.webp'),

  /// Measurements empty state (`mesures.webp`).
  mesures('assets/illustrations/mesures.webp'),

  /// Latency benchmark (`latence.webp`).
  latence('assets/illustrations/latence.webp'),

  /// Benchmark run (`banc-de-mesure.webp`).
  bancDeMesure('assets/illustrations/banc-de-mesure.webp'),

  /// Image classification (`vision.webp`).
  vision('assets/illustrations/vision.webp'),

  /// Cloud unavailable (`cloud.webp`).
  cloud('assets/illustrations/cloud.webp'),

  /// Hot thermal warning — sole orange-yellow illustration (`thermique-chaud`).
  thermiqueChaud('assets/illustrations/thermique-chaud.webp'),

  /// Error state (`erreur.webp`).
  erreur('assets/illustrations/erreur.webp');

  new(this.assetPath);

  /// Relative asset path inside the `ui` package.
  final String assetPath;
}

/// Renders a 64 dp or 96 dp WebP illustration paired with a required [title].
class EaIllustration extends StatelessWidget {
  /// Creates an [EaIllustration].
  const new({
    required this.asset,
    required this.title,
    this.subtitle,
    this.size = EaSize.illustrationM,
    super.key,
  });

  /// Which curated WebP illustration to render.
  final EaIllustrationAsset asset;

  /// Required French title accompanying the illustration.
  final String title;

  /// Optional muted explanatory subtitle.
  final String? subtitle;

  /// Display dimension (`64` or `96` dp).
  final double size;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          asset.assetPath,
          package: 'ui',
          width: size,
          height: size,
          cacheWidth: EaSize.illustrationCacheWidth,
          fit: BoxFit.contain,
          excludeFromSemantics: true,
        ),
        const SizedBox(height: EaSpace.s3),
        Text(
          title,
          style: textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        if (subtitle != null) ...[
          const SizedBox(height: EaSpace.s2),
          Text(
            subtitle!,
            style: textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}
