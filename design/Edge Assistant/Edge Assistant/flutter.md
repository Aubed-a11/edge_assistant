# Correspondance Flutter

Fichier prêt à l'emploi : `project/handoff/ea_theme.dart` (généré depuis `tokens.json`). Accès dans un widget : `Theme.of(context).colorScheme.*`, `Theme.of(context).textTheme.*` et `context.ea.*` pour les tokens métier.

## ColorScheme (Material 3, `Brightness.dark`)

| Champ `ColorScheme` | Token | Valeur | Note |
|---|---|---|---|
| `primary` | `brand` | `#9f7cff` | Accent : interrupteur, curseur, indicateur de progression. |
| `onPrimary` | `on-inverse` | `#07060b` |  |
| `primaryContainer` | `brand-container` | `#1d0f4a` |  |
| `onPrimaryContainer` | `on-brand-container` | `#ddd0ff` |  |
| `secondary` | `brand-text` | `#c0a8ff` | Liens. |
| `onSecondary` | `on-inverse` | `#07060b` |  |
| `secondaryContainer` | `brand-container` | `#1d0f4a` | NavigationBar s'en sert pour l'indicateur d'onglet actif. |
| `onSecondaryContainer` | `on-brand-container` | `#ddd0ff` |  |
| `tertiary` | `provenance-cloud` | `#8fdcff` | Ne pas utiliser directement : passer par EaTokens. |
| `onTertiary` | `on-inverse` | `#07060b` |  |
| `tertiaryContainer` | `provenance-cloud-container` | `#0b2a3a` |  |
| `onTertiaryContainer` | `provenance-cloud` | `#8fdcff` |  |
| `error` | `error` | `#ff9b8f` |  |
| `onError` | `on-inverse` | `#07060b` |  |
| `errorContainer` | `error-container` | `#3a1412` |  |
| `onErrorContainer` | `error` | `#ff9b8f` |  |
| `surface` | `bg-base` | `#07060b` | Scaffold.backgroundColor. |
| `onSurface` | `text-primary` | `#f4f2fa` |  |
| `onSurfaceVariant` | `text-secondary` | `#bdb7cf` |  |
| `surfaceContainerLowest` | `bg-base` | `#07060b` |  |
| `surfaceContainerLow` | `surface-sunken` | `#0d0b14` |  |
| `surfaceContainer` | `surface-raised` | `#1c1928` | NavigationBar, BottomSheet. |
| `surfaceContainerHigh` | `surface-raised` | `#1c1928` |  |
| `surfaceContainerHighest` | `surface-pressed` | `#252134` |  |
| `outline` | `stroke-strong` | `#ffffff66` | OutlinedButton : contour 3:1. |
| `outlineVariant` | `stroke-hairline` | `#ffffff1f` | Liseré des cartes, Divider. |
| `scrim` | `scrim` | `#000000b8` |  |
| `inverseSurface` | `surface-inverse` | `#f4f2fa` | SnackBar. |
| `onInverseSurface` | `on-inverse` | `#07060b` |  |
| `inversePrimary` | `brand-container` | `#1d0f4a` | Aucun usage dans l'app. |
| `shadow` | — | `#000000` | Utilisé seulement par `elevation-1`. |
| `surfaceTint` | — | transparent | Pas de teinte d'élévation : le liseré fait la séparation. |

## TextTheme

| Rôle M3 | Style | Police | Taille / interligne | Graisse | Interlettrage |
|---|---|---|---|---|---|
| `displayLarge` | `display-l` | Outfit | 40 / 44 dp | 300 | -0.02 em |
| `displayMedium` | `display-m` | Outfit | 32 / 38 dp | 300 | -0.02 em |
| `headlineSmall` | `headline` | Outfit | 24 / 30 dp | 400 | -0.01 em |
| `titleLarge` | `title-l` | Outfit | 20 / 26 dp | 500 | 0 em |
| `titleMedium` | `title-m` | Outfit | 16 / 22 dp | 500 | 0 em |
| `titleSmall` | `title-s` | Outfit | 14 / 20 dp | 500 | 0 em |
| `bodyLarge` | `body-l` | Outfit | 16 / 24 dp | 400 | 0 em |
| `bodyMedium` | `body-m` | Outfit | 14 / 20 dp | 400 | 0 em |
| `bodySmall` | `body-s` | Outfit | 12 / 16 dp | 400 | 0.01 em |
| `labelLarge` | `label-l` | Outfit | 14 / 20 dp | 500 | 0.01 em |
| `labelMedium` | `label-m` | Outfit | 12 / 16 dp | 500 | 0.02 em |
| `labelSmall` | `label-s` | Outfit | 11 / 14 dp | 500 | 0.03 em |
| `EaTokens.metricLarge` | `metric-l` | JetBrains Mono | 28 / 32 dp | 500 | -0.01 em |
| `EaTokens.metricMedium` | `metric-m` | JetBrains Mono | 16 / 20 dp | 500 | 0 em |
| `EaTokens.metricSmall` | `metric-s` | JetBrains Mono | 12 / 16 dp | 400 | 0 em |

Rôles M3 non listés (`displaySmall`, `headlineLarge`, `headlineMedium`) : non utilisés, ils gardent la valeur Material par défaut. Ne pas les employer.

Les chiffres de mesure utilisent `FontFeature.tabularFigures()` pour que les colonnes ne bougent pas pendant le streaming.

## ThemeExtension `EaTokens`

| Champ | Token | Valeur |
|---|---|---|
| `surfaceGlass` | `surface-glass` | `#15121ed9` |
| `strokeHairline` | `stroke-hairline` | `#ffffff1f` |
| `strokeStrong` | `stroke-strong` | `#ffffff66` |
| `provenanceLocal` | `provenance-local` | `#c0a8ff` |
| `provenanceLocalAccent` | `provenance-local-accent` | `#e46fd2` |
| `provenanceLocalContainer` | `provenance-local-container` | `#1d0f4a` |
| `provenanceCloud` | `provenance-cloud` | `#8fdcff` |
| `provenanceCloudAccent` | `provenance-cloud-accent` | `#4a6cf7` |
| `provenanceCloudContainer` | `provenance-cloud-container` | `#0b2a3a` |
| `privacyProtected` | `privacy-protected` | `#c0a8ff` |
| `privacyProtectedContainer` | `privacy-protected-container` | `#1d0f4a` |
| `thermalNormal` | `thermal-normal` | `#bdb7cf` |
| `thermalWarm` | `thermal-warm` | `#f7c873` |
| `thermalWarmContainer` | `thermal-warm-container` | `#33240a` |
| `thermalHot` | `thermal-hot` | `#ff9b8f` |
| `thermalHotContainer` | `thermal-hot-container` | `#3a1412` |
| `networkWifi` | `network-wifi` | `#bdb7cf` |
| `networkCellular` | `network-cellular` | `#bdb7cf` |
| `networkOffline` | `network-offline` | `#f4f2fa` |
| `modeNormal` | `mode-normal` | `#bdb7cf` |
| `modeTest` | `mode-test` | `#8fe38a` |
| `modeTestContainer` | `mode-test-container` | `#132e12` |
| `success` | `success` | `#6fe3bf` |
| `successContainer` | `success-container` | `#0c2e26` |
| `warning` | `warning` | `#f4f2fa` |
| `warningContainer` | `warning-container` | `#252134` |
| `info` | `info` | `#bdb7cf` |
| `haloViolet` | `halo-violet` | `#7d55f2` |
| `haloMagenta` | `halo-magenta` | `#e46fd2` |
| `haloBlue` | `halo-blue` | `#4a6cf7` |
| `focusRing` | `focus-ring` | `#c0a8ff` |
| `metricLarge` / `metricMedium` / `metricSmall` | `metric-l` / `metric-m` / `metric-s` | JetBrains Mono, chiffres tabulaires |

## Constantes hors thème

- `EaSpace.s1 … s16` : grille de 4 dp (`space-1` = 4 … `space-16` = 64).
- `EaRadius.s / m / l / pill` : 12, 20, 28, 999.
- `EaMotion.fast / base / slow` : 100, 150, 200 ms ; `standard`, `decelerate` ; `fpsIdle` 60, `fpsGenerating` 30, `fpsTest` 0.

## Polices (pubspec.yaml)

Embarquer les fichiers en assets locaux. `google_fonts` télécharge à l'exécution : interdit, l'app doit marcher hors ligne.

```yaml
flutter:
  fonts:
    - family: Outfit
      fonts:
        - { asset: assets/fonts/Outfit-Light.ttf, weight: 300 }
        - { asset: assets/fonts/Outfit-Regular.ttf, weight: 400 }
        - { asset: assets/fonts/Outfit-Medium.ttf, weight: 500 }
        - { asset: assets/fonts/Outfit-SemiBold.ttf, weight: 600 }
    - family: JetBrainsMono
      fonts:
        - { asset: assets/fonts/JetBrainsMono-Regular.ttf, weight: 400 }
        - { asset: assets/fonts/JetBrainsMono-Medium.ttf, weight: 500 }
```

Les `.woff2` de `project/fonts/` servent à ce design system ; Flutter Android prend les `.ttf` officiels (licence OFL 1.1 pour les deux familles).

## Traductions obligatoires des effets

| Effet | Widget autorisé | Interdit |
|---|---|---|
| Halo violet | `DecoratedBox` + `Image.asset` (PNG/WebP pré-rendu, 360 × 806) ou `RadialGradient` statique | gradient animé, `ShaderMask` animé |
| Carte en verre | `DecoratedBox(color: ea.surfaceGlass, border: Border.all(color: ea.strokeHairline))` | `BackdropFilter`, `ImageFilter.blur` |
| Lueur de la sphère | sprite PNG + `Transform.rotate/scale` + `Opacity` dans un `RepaintBoundary` | `MaskFilter.blur`, `BoxShadow` large calculés à chaque image |
| Points réactifs | `CustomPainter` (≤ 64 cercles, `drawPoints`) piloté par l'amplitude | particules, physique |
| Ombre | `elevation: 0` ou `1` | ombres larges et diffuses |
