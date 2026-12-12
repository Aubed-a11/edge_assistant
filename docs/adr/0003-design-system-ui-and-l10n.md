# ADR 0003 — Design system Flutter, localisation et budget d'animation (I2)

- **Statut** : Accepté
- **Date** : 2026-12-12
- **Incrément** : I2 (UI sur faux adaptateurs)

## Contexte

L'incrément I2 implémente l'interface utilisateur sombre (`360 × 806 dp` Tecno Spark
10) et le design system `EaTokens` / `Ea*` dans `packages/ui`, branchés sur les
faux adaptateurs de `package:domain/fakes.dart` via `app/lib/main.dart`.

## Décisions

1. **Polices OFL `.ttf` embarquées dans `packages/ui` (`package: 'ui'`)**
   - `Outfit` (300, 400, 500, 600) et `JetBrainsMono` (400, 500) sont embarquées
     localement dans `packages/ui/assets/fonts/` (`google_fonts` est interdit).
   - `eaTextTheme` et `EaTokens` déclarent `package: 'ui'` pour que les polices
     soient résolues aussi bien dans les tests de `packages/ui` que depuis `app`.

2. **Icônes et illustrations**
   - Icônes : `material_symbols_icons` (`Symbols.*_rounded`, poids `300`, grade
     `-25`, fill `0`).
   - 11 illustrations WebP 192 px copiées dans `packages/ui/assets/illustrations/`
     et décodées à `cacheWidth: 192` via `EaIllustration`.

3. **Sphère vocale (`EaVoiceOrb`) et budget GPU PowerVR GE8320**
   - Aucun `BackdropFilter`, aucun `InkSparkle` (`InkRipple.splashFactory`
     utilisé partout), aucun `MaskFilter.blur` calculé à chaque image.
   - La lueur de la sphère utilise un sprite PNG pré-rendu
     (`assets/sprites/orb_glow.png`, 256×256) animé uniquement en rotation,
     échelle et opacité dans un `RepaintBoundary`, avec 48 points (`<= 64`)
     dessinés par `CustomPainter`.
   - Budgets stricts : `60 i/s` au repos/écoute, plafonné à `<= 30 i/s` sans
     calcul par point pendant la génération, `0 i/s` (statique) en mode test,
     erreur, `reduceMotion`, ou si le réglage système désactive les animations.

4. **Localisation FR par ARB (`flutter gen-l10n`) et exclusion `lakos`**
   - Tous les textes d'interface sont générés depuis `packages/ui/lib/l10n/app_fr.arb`
     dans `packages/ui/lib/src/l10n/generated/` (`EaLocalizations`).
   - Comme le code généré par `flutter gen-l10n` comporte un import croisé entre
     `ea_localizations.dart` et `ea_localizations_fr.dart`, `tools/ci/dependency_checker.dart`
     passe `-i **/generated/**` à `lakos --no-cycles-allowed` (en cohérence avec
     l'exclusion `**/generated/**` de `analysis_options.yaml`), tout en continuant
     à détecter tout cycle dans le code applicatif.

5. **Branchement hexagonal dans `app`**
   - `packages/ui` dépend uniquement de `domain` et `application` (jamais de
     `package:domain/fakes.dart`, ni d'`adapters`, ni de moteurs).
   - `app/lib/main.dart` injecte les 13 faux adaptateurs via `ProviderScope.overrides`
     et précharge `localLlm` et `localVision` en arrière-plan dès le démarrage.

## Conséquences

- Toutes les maquettes et parcours I2 (Assistant, « Pourquoi local ? », Vision,
  Réglages, mode test) fonctionnent hors ligne sans moteur natif.
- Le passage aux vrais adaptateurs (I3–I5) et à `engine_tflite` utilisateur
  s'effectuera uniquement en remplaçant les overrides dans `app/lib/main.dart`.
