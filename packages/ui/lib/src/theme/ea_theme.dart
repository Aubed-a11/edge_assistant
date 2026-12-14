/// Edge Assistant design system theme, tokens, and motion constants.
///
/// Generated and adapted from `design/tokens.json` and `design/ea_theme.dart`.
/// Dark theme only, zero hardcoded values in widgets, no `BackdropFilter` or
/// `InkSparkle` (PowerVR GE8320 GPU budget).
library;

import 'package:material_ui/material_ui.dart';

/// Raw and semantic color palette tokens for Edge Assistant.
abstract final class EaColors {
  /// Base quasi-black background (`bg-base`).
  static const Color bgBase = Color(0xFF07060B);

  /// Primary brand violet accent (`brand`).
  static const Color brand = Color(0xFF9F7CFF);

  /// Brand container background (`brand-container`).
  static const Color brandContainer = Color(0xFF1D0F4A);

  /// Brand text / link color (`brand-text`).
  static const Color brandText = Color(0xFFC0A8FF);

  /// Error foreground (`error`).
  static const Color error = Color(0xFFFF9B8F);

  /// Error container background (`error-container`).
  static const Color errorContainer = Color(0xFF3A1412);

  /// Solid 2 dp focus ring color (`focus-ring`).
  static const Color focusRing = Color(0xFFC0A8FF);

  /// Static background halo blue (`halo-blue`).
  static const Color haloBlue = Color(0xFF4A6CF7);

  /// Static background halo magenta (`halo-magenta`).
  static const Color haloMagenta = Color(0xFFE46FD2);

  /// Static background halo violet (`halo-violet`).
  static const Color haloViolet = Color(0xFF7D55F2);

  /// Neutral informational foreground (`info`).
  static const Color info = Color(0xFFBDB7CF);

  /// Normal operating mode foreground (`mode-normal`).
  static const Color modeNormal = Color(0xFFBDB7CF);

  /// Benchmark test mode green foreground (`mode-test`).
  static const Color modeTest = Color(0xFF8FE38A);

  /// Benchmark test mode container (`mode-test-container`).
  static const Color modeTestContainer = Color(0xFF132E12);

  /// Cellular network foreground (`network-cellular`).
  static const Color networkCellular = Color(0xFFBDB7CF);

  /// Offline network foreground (`network-offline`).
  static const Color networkOffline = Color(0xFFF4F2FA);

  /// Wi-Fi network foreground (`network-wifi`).
  static const Color networkWifi = Color(0xFFBDB7CF);

  /// Text/icon on `brandContainer` (`on-brand-container`).
  static const Color onBrandContainer = Color(0xFFDDD0FF);

  /// Text/icon on `surfaceInverse` (`on-inverse`).
  static const Color onInverse = Color(0xFF07060B);

  /// Privacy protected foreground (`privacy-protected`).
  static const Color privacyProtected = Color(0xFFC0A8FF);

  /// Privacy protected container (`privacy-protected-container`).
  static const Color privacyProtectedContainer = Color(0xFF1D0F4A);

  /// Cloud provenance foreground (`provenance-cloud`).
  static const Color provenanceCloud = Color(0xFF8FDCFF);

  /// Cloud provenance secondary accent (`provenance-cloud-accent`).
  static const Color provenanceCloudAccent = Color(0xFF4A6CF7);

  /// Cloud provenance container (`provenance-cloud-container`).
  static const Color provenanceCloudContainer = Color(0xFF0B2A3A);

  /// Local provenance foreground (`provenance-local`).
  static const Color provenanceLocal = Color(0xFFC0A8FF);

  /// Local provenance secondary accent (`provenance-local-accent`).
  static const Color provenanceLocalAccent = Color(0xFFE46FD2);

  /// Local provenance container (`provenance-local-container`).
  static const Color provenanceLocalContainer = Color(0xFF1D0F4A);

  /// Modal scrim backdrop (`scrim`).
  static const Color scrim = Color(0xB8000000);

  /// 1 dp hairline card/strip stroke (`stroke-hairline`).
  static const Color strokeHairline = Color(0x1FFFFFFF);

  /// 1 dp high-contrast control stroke (`stroke-strong`).
  static const Color strokeStrong = Color(0x66FFFFFF);

  /// Success foreground (`success`).
  static const Color success = Color(0xFF6FE3BF);

  /// Success container (`success-container`).
  static const Color successContainer = Color(0xFF0C2E26);

  /// 85% opaque glass card surface without blur (`surface-glass`).
  static const Color surfaceGlass = Color(0xD915121E);

  /// Inverse surface for primary white pill button (`surface-inverse`).
  static const Color surfaceInverse = Color(0xFFF4F2FA);

  /// Pressed surface state (`surface-pressed`).
  static const Color surfacePressed = Color(0xFF252134);

  /// Opaque raised surface for sheets and bottom nav (`surface-raised`).
  static const Color surfaceRaised = Color(0xFF1C1928);

  /// Sunken surface for inputs and chart tracks (`surface-sunken`).
  static const Color surfaceSunken = Color(0xFF0D0B14);

  /// Disabled foreground (`text-disabled`).
  static const Color textDisabled = Color(0xFF6F6988);

  /// Primary text (`text-primary`).
  static const Color textPrimary = Color(0xFFF4F2FA);

  /// Secondary muted text (`text-secondary`).
  static const Color textSecondary = Color(0xFFBDB7CF);

  /// Tertiary metadata text (`text-tertiary`).
  static const Color textTertiary = Color(0xFF9A94B0);

  /// Hot thermal state foreground (`thermal-hot`).
  static const Color thermalHot = Color(0xFFFF9B8F);

  /// Hot thermal container (`thermal-hot-container`).
  static const Color thermalHotContainer = Color(0xFF3A1412);

  /// Normal thermal foreground (`thermal-normal`).
  static const Color thermalNormal = Color(0xFFBDB7CF);

  /// Warm thermal amber foreground — exclusive use of yellow (`thermal-warm`).
  static const Color thermalWarm = Color(0xFFF7C873);

  /// Warm thermal container (`thermal-warm-container`).
  static const Color thermalWarmContainer = Color(0xFF33240A);

  /// Non-thermal warning foreground (`warning`).
  static const Color warning = Color(0xFFF4F2FA);

  /// Non-thermal warning container (`warning-container`).
  static const Color warningContainer = Color(0xFF252134);

  /// Shadow color (`#000000`).
  static const Color shadow = Color(0xFF000000);
}

/// 4 dp spacing grid tokens (`space-1` .. `space-16`).
abstract final class EaSpace {
  /// 4 dp (`space-1`).
  static const double s1 = 4;

  /// 8 dp (`space-2`).
  static const double s2 = 8;

  /// 12 dp (`space-3`).
  static const double s3 = 12;

  /// 16 dp (`space-4`).
  static const double s4 = 16;

  /// 20 dp (`space-5`).
  static const double s5 = 20;

  /// 24 dp (`space-6`).
  static const double s6 = 24;

  /// 32 dp (`space-8`).
  static const double s8 = 32;

  /// 40 dp (`space-10`).
  static const double s10 = 40;

  /// 48 dp (`space-12`).
  static const double s12 = 48;

  /// 64 dp (`space-16`).
  static const double s16 = 64;
}

/// Corner radius tokens (`radius-s` .. `radius-pill`).
abstract final class EaRadius {
  /// 12 dp (`radius-s`).
  static const double s = 12;

  /// 20 dp (`radius-m`).
  static const double m = 20;

  /// 28 dp (`radius-l`).
  static const double l = 28;

  /// Pill radius (`radius-pill`).
  static const double pill = 999;
}

/// Component sizing tokens derived from `tokens.json` / `tokens.css`.
abstract final class EaSize {
  /// 48 dp minimum touch target (`size-touch`).
  static const double touch = 48;

  /// 16 dp pill/strip icon (`size-icon-s`).
  static const double iconS = 16;

  /// 20 dp tile icon (`size-icon-m`).
  static const double iconM = 20;

  /// 24 dp navigation icon (`size-icon-l`).
  static const double iconL = 24;

  /// 40 dp rounded square icon tile (`size-icon-tile`).
  static const double iconTile = 40;

  /// 1 dp hairline / secondary button border (`size-stroke`).
  static const double stroke = 1;

  /// 2 dp focus ring width (`size-focus`).
  static const double focus = 2;

  /// 32 dp status strip height (`size-status-strip`).
  static const double statusStrip = 32;

  /// 64 dp bottom navigation bar height (`size-nav`).
  static const double nav = 64;

  /// 128 dp voice orb diameter (`size-orb`).
  static const double orb = 128;

  /// 24 dp compact badge height.
  static const double badgeHeight = 24;

  /// 28 dp interactive filter tag height.
  static const double tagHeight = 28;

  /// 56 dp active navigation pill indicator width.
  static const double navIndicatorWidth = 56;

  /// 28 dp active navigation pill indicator height.
  static const double navIndicatorHeight = 28;

  /// 64 dp compact 3D illustration size.
  static const double illustrationS = 64;

  /// 96 dp large 3D illustration size.
  static const double illustrationM = 96;

  /// 192 px decoded WebP cache width (`cacheWidth: 192`).
  static const int illustrationCacheWidth = 192;

  /// 240 dp max width for user message bubbles.
  static const double userBubbleMaxWidth = 240;

  /// 360 dp target screen width (Tecno Spark 10).
  static const double frameWidth = 360;

  /// 806 dp target screen height (Tecno Spark 10).
  static const double frameHeight = 806;

  /// 3 dp reactive orb dot diameter.
  static const double orbDotDiameter = 3;

  /// 48 reactive points painted around `EaVoiceOrb` (`<= 64`).
  static const int orbDotCount = 48;

  /// 4 dp bottom-sheet drag handle height.
  static const double sheetHandleHeight = 4;

  /// 36 dp bottom-sheet drag handle width.
  static const double sheetHandleWidth = 36;

  /// 160 dp max height for the captured photo preview thumbnail in Vision.
  static const double visionThumbnailMaxHeight = 160;

  /// 76 dp compact voice orb diameter for short or landscape viewports.
  static const double orbCompact = 76;

  /// 640 dp centered maximum content width on wide screens and tablets.
  static const double contentMaxWidth = 640;

  /// 560 dp maximum modal bottom sheet width on wide screens and tablets.
  static const double sheetMaxWidth = 560;

  /// 340 dp narrow-screen breakpoint switching outer margin from 16 to 12 dp.
  static const double compactWidthBreakpoint = 340;

  /// 520 dp compact-height breakpoint triggering dense or landscape layouts.
  static const double compactHeightBreakpoint = 520;

  /// 560 dp landscape-width breakpoint enabling two-column split layouts.
  static const double landscapeBreakpointWidth = 560;

  /// 600 dp wide/tablet breakpoint increasing outer horizontal padding.
  static const double wideBreakpointWidth = 600;

  /// 220 dp fixed side panel width for controls in landscape two-column mode.
  static const double landscapeSidePanelWidth = 220;
}

/// Opacity and static halo alpha tokens.
abstract final class EaOpacity {
  /// 8% hover / focus overlay (`opacity-hover`).
  static const double hover = 0.08;

  /// 12% pressed overlay (`opacity-pressed`).
  static const double pressed = 0.12;

  /// 38% disabled content opacity (`opacity-disabled`).
  static const double disabled = 0.38;

  /// 45% alpha for static violet background halo.
  static const double haloViolet = 0.45;

  /// 22% alpha for static magenta and blue background halos.
  static const double haloAccent = 0.22;

  /// Minimum dot opacity on `EaVoiceOrb`.
  static const double orbDotMin = 0.35;
}

/// Motion duration, curve, and frame-rate budget tokens.
abstract final class EaMotion {
  /// 100 ms touch feedback (`duration-fast`).
  static const Duration fast = Duration(milliseconds: 100);

  /// 150 ms state transitions (`duration-base`).
  static const Duration base = Duration(milliseconds: 150);

  /// 200 ms sheets and tab transitions (`duration-slow`).
  static const Duration slow = Duration(milliseconds: 200);

  /// M3 standard easing curve (`easing-standard`).
  static const Curve standard = Cubic(0.2, 0, 0, 1);

  /// M3 decelerate easing curve (`easing-decelerate`).
  static const Curve decelerate = Cubic(0.05, 0.7, 0.1, 1);

  /// Idle/listening orb frame-rate budget (`fps-idle`).
  static const int fpsIdle = 60;

  /// Generating orb frame-rate budget (`fps-generating`).
  static const int fpsGenerating = 30;

  /// Static orb budget for test mode / reduce motion (`fps-test`).
  static const int fpsTest = 0;
}

TextStyle _outfit(
  double size,
  double lineHeight,
  FontWeight weight,
  double letterSpacingEm,
) =>
    TextStyle(
      fontFamily: 'Outfit',
      package: 'ui',
      fontSize: size,
      height: lineHeight / size,
      fontWeight: weight,
      letterSpacing: letterSpacingEm * size,
      leadingDistribution: TextLeadingDistribution.even,
    );

TextStyle _mono(
  double size,
  double lineHeight,
  FontWeight weight,
  double letterSpacingEm,
) =>
    TextStyle(
      fontFamily: 'JetBrainsMono',
      package: 'ui',
      fontSize: size,
      height: lineHeight / size,
      fontWeight: weight,
      letterSpacing: letterSpacingEm * size,
      leadingDistribution: TextLeadingDistribution.even,
      fontFeatures: const [FontFeature.tabularFigures()],
      color: EaColors.textPrimary,
    );

/// Material 3 [TextTheme] backed by bundled Outfit font assets.
final TextTheme eaTextTheme = TextTheme(
  displayLarge: _outfit(40, 44, FontWeight.w300, -0.02),
  displayMedium: _outfit(32, 38, FontWeight.w300, -0.02),
  headlineSmall: _outfit(24, 30, FontWeight.w400, -0.01),
  titleLarge: _outfit(20, 26, FontWeight.w500, 0),
  titleMedium: _outfit(16, 22, FontWeight.w500, 0),
  titleSmall: _outfit(14, 20, FontWeight.w500, 0),
  bodyLarge: _outfit(16, 24, FontWeight.w400, 0),
  bodyMedium: _outfit(14, 20, FontWeight.w400, 0),
  bodySmall: _outfit(12, 16, FontWeight.w400, 0.01),
  labelLarge: _outfit(14, 20, FontWeight.w500, 0.01),
  labelMedium: _outfit(12, 16, FontWeight.w500, 0.02),
  labelSmall: _outfit(11, 14, FontWeight.w500, 0.03),
).apply(
  bodyColor: EaColors.textPrimary,
  displayColor: EaColors.textPrimary,
);

/// Material 3 dark [ColorScheme] mapped from `tokens.json`.
const ColorScheme eaColorScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: EaColors.brand,
  onPrimary: EaColors.onInverse,
  primaryContainer: EaColors.brandContainer,
  onPrimaryContainer: EaColors.onBrandContainer,
  secondary: EaColors.brandText,
  onSecondary: EaColors.onInverse,
  secondaryContainer: EaColors.brandContainer,
  onSecondaryContainer: EaColors.onBrandContainer,
  tertiary: EaColors.provenanceCloud,
  onTertiary: EaColors.onInverse,
  tertiaryContainer: EaColors.provenanceCloudContainer,
  onTertiaryContainer: EaColors.provenanceCloud,
  error: EaColors.error,
  onError: EaColors.onInverse,
  errorContainer: EaColors.errorContainer,
  onErrorContainer: EaColors.error,
  surface: EaColors.bgBase,
  onSurface: EaColors.textPrimary,
  onSurfaceVariant: EaColors.textSecondary,
  surfaceContainerLowest: EaColors.bgBase,
  surfaceContainerLow: EaColors.surfaceSunken,
  surfaceContainer: EaColors.surfaceRaised,
  surfaceContainerHigh: EaColors.surfaceRaised,
  surfaceContainerHighest: EaColors.surfacePressed,
  outline: EaColors.strokeStrong,
  outlineVariant: EaColors.strokeHairline,
  scrim: EaColors.scrim,
  inverseSurface: EaColors.surfaceInverse,
  onInverseSurface: EaColors.onInverse,
  inversePrimary: EaColors.brandContainer,
  shadow: EaColors.shadow,
  surfaceTint: Colors.transparent,
);

/// Semantic [ThemeExtension] exposing Edge Assistant domain tokens.
@immutable
class EaTokens extends ThemeExtension<EaTokens> {
  /// Creates an [EaTokens] theme extension.
  const new({
    required this.surfaceGlass,
    required this.strokeHairline,
    required this.strokeStrong,
    required this.provenanceLocal,
    required this.provenanceLocalAccent,
    required this.provenanceLocalContainer,
    required this.provenanceCloud,
    required this.provenanceCloudAccent,
    required this.provenanceCloudContainer,
    required this.privacyProtected,
    required this.privacyProtectedContainer,
    required this.thermalNormal,
    required this.thermalWarm,
    required this.thermalWarmContainer,
    required this.thermalHot,
    required this.thermalHotContainer,
    required this.networkWifi,
    required this.networkCellular,
    required this.networkOffline,
    required this.modeNormal,
    required this.modeTest,
    required this.modeTestContainer,
    required this.success,
    required this.successContainer,
    required this.warning,
    required this.warningContainer,
    required this.info,
    required this.haloViolet,
    required this.haloMagenta,
    required this.haloBlue,
    required this.focusRing,
    required this.metricLarge,
    required this.metricMedium,
    required this.metricSmall,
  });

  /// Default dark token set for Edge Assistant.
  static final EaTokens dark = EaTokens(
    surfaceGlass: EaColors.surfaceGlass,
    strokeHairline: EaColors.strokeHairline,
    strokeStrong: EaColors.strokeStrong,
    provenanceLocal: EaColors.provenanceLocal,
    provenanceLocalAccent: EaColors.provenanceLocalAccent,
    provenanceLocalContainer: EaColors.provenanceLocalContainer,
    provenanceCloud: EaColors.provenanceCloud,
    provenanceCloudAccent: EaColors.provenanceCloudAccent,
    provenanceCloudContainer: EaColors.provenanceCloudContainer,
    privacyProtected: EaColors.privacyProtected,
    privacyProtectedContainer: EaColors.privacyProtectedContainer,
    thermalNormal: EaColors.thermalNormal,
    thermalWarm: EaColors.thermalWarm,
    thermalWarmContainer: EaColors.thermalWarmContainer,
    thermalHot: EaColors.thermalHot,
    thermalHotContainer: EaColors.thermalHotContainer,
    networkWifi: EaColors.networkWifi,
    networkCellular: EaColors.networkCellular,
    networkOffline: EaColors.networkOffline,
    modeNormal: EaColors.modeNormal,
    modeTest: EaColors.modeTest,
    modeTestContainer: EaColors.modeTestContainer,
    success: EaColors.success,
    successContainer: EaColors.successContainer,
    warning: EaColors.warning,
    warningContainer: EaColors.warningContainer,
    info: EaColors.info,
    haloViolet: EaColors.haloViolet,
    haloMagenta: EaColors.haloMagenta,
    haloBlue: EaColors.haloBlue,
    focusRing: EaColors.focusRing,
    metricLarge: _mono(28, 32, FontWeight.w500, -0.01),
    metricMedium: _mono(16, 20, FontWeight.w500, 0),
    metricSmall: _mono(12, 16, FontWeight.w400, 0),
  );

  /// 85% opaque glass card surface (`surface-glass`).
  final Color surfaceGlass;

  /// 1 dp hairline card/strip stroke (`stroke-hairline`).
  final Color strokeHairline;

  /// 1 dp strong border (`stroke-strong`).
  final Color strokeStrong;

  /// Local provenance foreground (`provenance-local`).
  final Color provenanceLocal;

  /// Local provenance reflection (`provenance-local-accent`).
  final Color provenanceLocalAccent;

  /// Local provenance badge container (`provenance-local-container`).
  final Color provenanceLocalContainer;

  /// Cloud provenance foreground (`provenance-cloud`).
  final Color provenanceCloud;

  /// Cloud provenance reflection (`provenance-cloud-accent`).
  final Color provenanceCloudAccent;

  /// Cloud provenance badge container (`provenance-cloud-container`).
  final Color provenanceCloudContainer;

  /// Privacy protected foreground (`privacy-protected`).
  final Color privacyProtected;

  /// Privacy protected container (`privacy-protected-container`).
  final Color privacyProtectedContainer;

  /// Normal thermal foreground (`thermal-normal`).
  final Color thermalNormal;

  /// Warm thermal amber foreground (`thermal-warm`).
  final Color thermalWarm;

  /// Warm thermal container (`thermal-warm-container`).
  final Color thermalWarmContainer;

  /// Hot thermal foreground (`thermal-hot`).
  final Color thermalHot;

  /// Hot thermal container (`thermal-hot-container`).
  final Color thermalHotContainer;

  /// Wi-Fi status foreground (`network-wifi`).
  final Color networkWifi;

  /// Cellular status foreground (`network-cellular`).
  final Color networkCellular;

  /// Offline status foreground (`network-offline`).
  final Color networkOffline;

  /// Normal mode foreground (`mode-normal`).
  final Color modeNormal;

  /// Benchmark test mode foreground (`mode-test`).
  final Color modeTest;

  /// Benchmark test mode container (`mode-test-container`).
  final Color modeTestContainer;

  /// Success foreground (`success`).
  final Color success;

  /// Success container (`success-container`).
  final Color successContainer;

  /// Neutral warning foreground (`warning`).
  final Color warning;

  /// Neutral warning container (`warning-container`).
  final Color warningContainer;

  /// Neutral info foreground (`info`).
  final Color info;

  /// Background halo violet (`halo-violet`).
  final Color haloViolet;

  /// Background halo magenta (`halo-magenta`).
  final Color haloMagenta;

  /// Background halo blue (`halo-blue`).
  final Color haloBlue;

  /// 2 dp focus ring color (`focus-ring`).
  final Color focusRing;

  /// Large monospace tabular metric style (`metric-l`).
  final TextStyle metricLarge;

  /// Medium monospace tabular metric style (`metric-m`).
  final TextStyle metricMedium;

  /// Small monospace tabular metric style (`metric-s`).
  final TextStyle metricSmall;

  @override
  EaTokens copyWith({
    Color? surfaceGlass,
    Color? strokeHairline,
    Color? strokeStrong,
    Color? provenanceLocal,
    Color? provenanceLocalAccent,
    Color? provenanceLocalContainer,
    Color? provenanceCloud,
    Color? provenanceCloudAccent,
    Color? provenanceCloudContainer,
    Color? privacyProtected,
    Color? privacyProtectedContainer,
    Color? thermalNormal,
    Color? thermalWarm,
    Color? thermalWarmContainer,
    Color? thermalHot,
    Color? thermalHotContainer,
    Color? networkWifi,
    Color? networkCellular,
    Color? networkOffline,
    Color? modeNormal,
    Color? modeTest,
    Color? modeTestContainer,
    Color? success,
    Color? successContainer,
    Color? warning,
    Color? warningContainer,
    Color? info,
    Color? haloViolet,
    Color? haloMagenta,
    Color? haloBlue,
    Color? focusRing,
    TextStyle? metricLarge,
    TextStyle? metricMedium,
    TextStyle? metricSmall,
  }) =>
      EaTokens(
        surfaceGlass: surfaceGlass ?? this.surfaceGlass,
        strokeHairline: strokeHairline ?? this.strokeHairline,
        strokeStrong: strokeStrong ?? this.strokeStrong,
        provenanceLocal: provenanceLocal ?? this.provenanceLocal,
        provenanceLocalAccent:
            provenanceLocalAccent ?? this.provenanceLocalAccent,
        provenanceLocalContainer:
            provenanceLocalContainer ?? this.provenanceLocalContainer,
        provenanceCloud: provenanceCloud ?? this.provenanceCloud,
        provenanceCloudAccent:
            provenanceCloudAccent ?? this.provenanceCloudAccent,
        provenanceCloudContainer:
            provenanceCloudContainer ?? this.provenanceCloudContainer,
        privacyProtected: privacyProtected ?? this.privacyProtected,
        privacyProtectedContainer:
            privacyProtectedContainer ?? this.privacyProtectedContainer,
        thermalNormal: thermalNormal ?? this.thermalNormal,
        thermalWarm: thermalWarm ?? this.thermalWarm,
        thermalWarmContainer: thermalWarmContainer ?? this.thermalWarmContainer,
        thermalHot: thermalHot ?? this.thermalHot,
        thermalHotContainer: thermalHotContainer ?? this.thermalHotContainer,
        networkWifi: networkWifi ?? this.networkWifi,
        networkCellular: networkCellular ?? this.networkCellular,
        networkOffline: networkOffline ?? this.networkOffline,
        modeNormal: modeNormal ?? this.modeNormal,
        modeTest: modeTest ?? this.modeTest,
        modeTestContainer: modeTestContainer ?? this.modeTestContainer,
        success: success ?? this.success,
        successContainer: successContainer ?? this.successContainer,
        warning: warning ?? this.warning,
        warningContainer: warningContainer ?? this.warningContainer,
        info: info ?? this.info,
        haloViolet: haloViolet ?? this.haloViolet,
        haloMagenta: haloMagenta ?? this.haloMagenta,
        haloBlue: haloBlue ?? this.haloBlue,
        focusRing: focusRing ?? this.focusRing,
        metricLarge: metricLarge ?? this.metricLarge,
        metricMedium: metricMedium ?? this.metricMedium,
        metricSmall: metricSmall ?? this.metricSmall,
      );

  @override
  EaTokens lerp(EaTokens? other, double t) {
    if (other == null) return this;
    return EaTokens(
      surfaceGlass: Color.lerp(surfaceGlass, other.surfaceGlass, t)!,
      strokeHairline: Color.lerp(strokeHairline, other.strokeHairline, t)!,
      strokeStrong: Color.lerp(strokeStrong, other.strokeStrong, t)!,
      provenanceLocal: Color.lerp(provenanceLocal, other.provenanceLocal, t)!,
      provenanceLocalAccent: Color.lerp(
        provenanceLocalAccent,
        other.provenanceLocalAccent,
        t,
      )!,
      provenanceLocalContainer: Color.lerp(
        provenanceLocalContainer,
        other.provenanceLocalContainer,
        t,
      )!,
      provenanceCloud: Color.lerp(provenanceCloud, other.provenanceCloud, t)!,
      provenanceCloudAccent: Color.lerp(
        provenanceCloudAccent,
        other.provenanceCloudAccent,
        t,
      )!,
      provenanceCloudContainer: Color.lerp(
        provenanceCloudContainer,
        other.provenanceCloudContainer,
        t,
      )!,
      privacyProtected: Color.lerp(
        privacyProtected,
        other.privacyProtected,
        t,
      )!,
      privacyProtectedContainer: Color.lerp(
        privacyProtectedContainer,
        other.privacyProtectedContainer,
        t,
      )!,
      thermalNormal: Color.lerp(thermalNormal, other.thermalNormal, t)!,
      thermalWarm: Color.lerp(thermalWarm, other.thermalWarm, t)!,
      thermalWarmContainer: Color.lerp(
        thermalWarmContainer,
        other.thermalWarmContainer,
        t,
      )!,
      thermalHot: Color.lerp(thermalHot, other.thermalHot, t)!,
      thermalHotContainer: Color.lerp(
        thermalHotContainer,
        other.thermalHotContainer,
        t,
      )!,
      networkWifi: Color.lerp(networkWifi, other.networkWifi, t)!,
      networkCellular: Color.lerp(networkCellular, other.networkCellular, t)!,
      networkOffline: Color.lerp(networkOffline, other.networkOffline, t)!,
      modeNormal: Color.lerp(modeNormal, other.modeNormal, t)!,
      modeTest: Color.lerp(modeTest, other.modeTest, t)!,
      modeTestContainer: Color.lerp(
        modeTestContainer,
        other.modeTestContainer,
        t,
      )!,
      success: Color.lerp(success, other.success, t)!,
      successContainer: Color.lerp(
        successContainer,
        other.successContainer,
        t,
      )!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningContainer: Color.lerp(
        warningContainer,
        other.warningContainer,
        t,
      )!,
      info: Color.lerp(info, other.info, t)!,
      haloViolet: Color.lerp(haloViolet, other.haloViolet, t)!,
      haloMagenta: Color.lerp(haloMagenta, other.haloMagenta, t)!,
      haloBlue: Color.lerp(haloBlue, other.haloBlue, t)!,
      focusRing: Color.lerp(focusRing, other.focusRing, t)!,
      metricLarge: TextStyle.lerp(metricLarge, other.metricLarge, t)!,
      metricMedium: TextStyle.lerp(metricMedium, other.metricMedium, t)!,
      metricSmall: TextStyle.lerp(metricSmall, other.metricSmall, t)!,
    );
  }
}

/// Builds the single dark Material 3 [ThemeData] for Edge Assistant.
ThemeData eaTheme() => ThemeData(
  useMaterial3: true,
  colorScheme: eaColorScheme,
  textTheme: eaTextTheme,
  scaffoldBackgroundColor: EaColors.bgBase,
  splashFactory: InkRipple.splashFactory,
  extensions: [EaTokens.dark],
);

/// Convenient accessor for [EaTokens] on [BuildContext].
extension EaThemeX on BuildContext {
  /// Returns the active [EaTokens] extension from the nearest [Theme].
  EaTokens get ea => Theme.of(this).extension<EaTokens>()!;
}
