// Edge Assistant — généré depuis tokens.json. Ne pas éditer à la main.
// Polices à embarquer dans pubspec.yaml (assets locaux, PAS google_fonts : l'app tourne hors ligne).
import 'package:flutter/material.dart';

abstract final class EaColors {
  static const bgBase = Color(0xFF07060B); // bg-base
  static const brand = Color(0xFF9F7CFF); // brand
  static const brandContainer = Color(0xFF1D0F4A); // brand-container
  static const brandText = Color(0xFFC0A8FF); // brand-text
  static const error = Color(0xFFFF9B8F); // error
  static const errorContainer = Color(0xFF3A1412); // error-container
  static const focusRing = Color(0xFFC0A8FF); // focus-ring
  static const haloBlue = Color(0xFF4A6CF7); // halo-blue
  static const haloMagenta = Color(0xFFE46FD2); // halo-magenta
  static const haloViolet = Color(0xFF7D55F2); // halo-violet
  static const info = Color(0xFFBDB7CF); // info
  static const modeNormal = Color(0xFFBDB7CF); // mode-normal
  static const modeTest = Color(0xFF8FE38A); // mode-test
  static const modeTestContainer = Color(0xFF132E12); // mode-test-container
  static const networkCellular = Color(0xFFBDB7CF); // network-cellular
  static const networkOffline = Color(0xFFF4F2FA); // network-offline
  static const networkWifi = Color(0xFFBDB7CF); // network-wifi
  static const onBrandContainer = Color(0xFFDDD0FF); // on-brand-container
  static const onInverse = Color(0xFF07060B); // on-inverse
  static const privacyProtected = Color(0xFFC0A8FF); // privacy-protected
  static const privacyProtectedContainer = Color(0xFF1D0F4A); // privacy-protected-container
  static const provenanceCloud = Color(0xFF8FDCFF); // provenance-cloud
  static const provenanceCloudAccent = Color(0xFF4A6CF7); // provenance-cloud-accent
  static const provenanceCloudContainer = Color(0xFF0B2A3A); // provenance-cloud-container
  static const provenanceLocal = Color(0xFFC0A8FF); // provenance-local
  static const provenanceLocalAccent = Color(0xFFE46FD2); // provenance-local-accent
  static const provenanceLocalContainer = Color(0xFF1D0F4A); // provenance-local-container
  static const scrim = Color(0xB8000000); // scrim
  static const strokeHairline = Color(0x1FFFFFFF); // stroke-hairline
  static const strokeStrong = Color(0x66FFFFFF); // stroke-strong
  static const success = Color(0xFF6FE3BF); // success
  static const successContainer = Color(0xFF0C2E26); // success-container
  static const surfaceGlass = Color(0xD915121E); // surface-glass
  static const surfaceInverse = Color(0xFFF4F2FA); // surface-inverse
  static const surfacePressed = Color(0xFF252134); // surface-pressed
  static const surfaceRaised = Color(0xFF1C1928); // surface-raised
  static const surfaceSunken = Color(0xFF0D0B14); // surface-sunken
  static const textDisabled = Color(0xFF6F6988); // text-disabled
  static const textPrimary = Color(0xFFF4F2FA); // text-primary
  static const textSecondary = Color(0xFFBDB7CF); // text-secondary
  static const textTertiary = Color(0xFF9A94B0); // text-tertiary
  static const thermalHot = Color(0xFFFF9B8F); // thermal-hot
  static const thermalHotContainer = Color(0xFF3A1412); // thermal-hot-container
  static const thermalNormal = Color(0xFFBDB7CF); // thermal-normal
  static const thermalWarm = Color(0xFFF7C873); // thermal-warm
  static const thermalWarmContainer = Color(0xFF33240A); // thermal-warm-container
  static const warning = Color(0xFFF4F2FA); // warning
  static const warningContainer = Color(0xFF252134); // warning-container
}

abstract final class EaSpace {
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 20;
  static const double s6 = 24;
  static const double s8 = 32;
  static const double s10 = 40;
  static const double s12 = 48;
  static const double s16 = 64;
}

abstract final class EaRadius {
  static const double s = 12;
  static const double m = 20;
  static const double l = 28;
  static const double pill = 999;
}

abstract final class EaMotion {
  static const fast = Duration(milliseconds: 100);
  static const base = Duration(milliseconds: 150);
  static const slow = Duration(milliseconds: 200);
  static const standard = Cubic(0.2, 0, 0, 1);
  static const decelerate = Cubic(0.05, 0.7, 0.1, 1);
  static const int fpsIdle = 60;
  static const int fpsGenerating = 30;
  static const int fpsTest = 0; // sphère statique
}

TextStyle _t(String family, double size, double lh, FontWeight w, double lsEm) => TextStyle(
      fontFamily: family, fontSize: size, height: lh / size, fontWeight: w,
      letterSpacing: lsEm * size, leadingDistribution: TextLeadingDistribution.even);

final eaTextTheme = TextTheme(
  displayLarge: _t('Outfit', 40, 44, FontWeight.w300, -0.02), // display-l
  displayMedium: _t('Outfit', 32, 38, FontWeight.w300, -0.02), // display-m
  headlineSmall: _t('Outfit', 24, 30, FontWeight.w400, -0.01), // headline
  titleLarge: _t('Outfit', 20, 26, FontWeight.w500, 0), // title-l
  titleMedium: _t('Outfit', 16, 22, FontWeight.w500, 0), // title-m
  titleSmall: _t('Outfit', 14, 20, FontWeight.w500, 0), // title-s
  bodyLarge: _t('Outfit', 16, 24, FontWeight.w400, 0), // body-l
  bodyMedium: _t('Outfit', 14, 20, FontWeight.w400, 0), // body-m
  bodySmall: _t('Outfit', 12, 16, FontWeight.w400, 0.01), // body-s
  labelLarge: _t('Outfit', 14, 20, FontWeight.w500, 0.01), // label-l
  labelMedium: _t('Outfit', 12, 16, FontWeight.w500, 0.02), // label-m
  labelSmall: _t('Outfit', 11, 14, FontWeight.w500, 0.03), // label-s
).apply(bodyColor: EaColors.textPrimary, displayColor: EaColors.textPrimary);

const eaColorScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: EaColors.brand, // brand
  onPrimary: EaColors.onInverse, // on-inverse
  primaryContainer: EaColors.brandContainer, // brand-container
  onPrimaryContainer: EaColors.onBrandContainer, // on-brand-container
  secondary: EaColors.brandText, // brand-text
  onSecondary: EaColors.onInverse, // on-inverse
  secondaryContainer: EaColors.brandContainer, // brand-container
  onSecondaryContainer: EaColors.onBrandContainer, // on-brand-container
  tertiary: EaColors.provenanceCloud, // provenance-cloud
  onTertiary: EaColors.onInverse, // on-inverse
  tertiaryContainer: EaColors.provenanceCloudContainer, // provenance-cloud-container
  onTertiaryContainer: EaColors.provenanceCloud, // provenance-cloud
  error: EaColors.error, // error
  onError: EaColors.onInverse, // on-inverse
  errorContainer: EaColors.errorContainer, // error-container
  onErrorContainer: EaColors.error, // error
  surface: EaColors.bgBase, // bg-base
  onSurface: EaColors.textPrimary, // text-primary
  onSurfaceVariant: EaColors.textSecondary, // text-secondary
  surfaceContainerLowest: EaColors.bgBase, // bg-base
  surfaceContainerLow: EaColors.surfaceSunken, // surface-sunken
  surfaceContainer: EaColors.surfaceRaised, // surface-raised
  surfaceContainerHigh: EaColors.surfaceRaised, // surface-raised
  surfaceContainerHighest: EaColors.surfacePressed, // surface-pressed
  outline: EaColors.strokeStrong, // stroke-strong
  outlineVariant: EaColors.strokeHairline, // stroke-hairline
  scrim: EaColors.scrim, // scrim
  inverseSurface: EaColors.surfaceInverse, // surface-inverse
  onInverseSurface: EaColors.onInverse, // on-inverse
  inversePrimary: EaColors.brandContainer, // brand-container
  shadow: Color(0xFF000000),
  surfaceTint: Color(0x00000000), // pas de teinte d'élévation
);

@immutable
class EaTokens extends ThemeExtension<EaTokens> {
  const EaTokens({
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

  final Color surfaceGlass; // surface-glass
  final Color strokeHairline; // stroke-hairline
  final Color strokeStrong; // stroke-strong
  final Color provenanceLocal; // provenance-local
  final Color provenanceLocalAccent; // provenance-local-accent
  final Color provenanceLocalContainer; // provenance-local-container
  final Color provenanceCloud; // provenance-cloud
  final Color provenanceCloudAccent; // provenance-cloud-accent
  final Color provenanceCloudContainer; // provenance-cloud-container
  final Color privacyProtected; // privacy-protected
  final Color privacyProtectedContainer; // privacy-protected-container
  final Color thermalNormal; // thermal-normal
  final Color thermalWarm; // thermal-warm
  final Color thermalWarmContainer; // thermal-warm-container
  final Color thermalHot; // thermal-hot
  final Color thermalHotContainer; // thermal-hot-container
  final Color networkWifi; // network-wifi
  final Color networkCellular; // network-cellular
  final Color networkOffline; // network-offline
  final Color modeNormal; // mode-normal
  final Color modeTest; // mode-test
  final Color modeTestContainer; // mode-test-container
  final Color success; // success
  final Color successContainer; // success-container
  final Color warning; // warning
  final Color warningContainer; // warning-container
  final Color info; // info
  final Color haloViolet; // halo-violet
  final Color haloMagenta; // halo-magenta
  final Color haloBlue; // halo-blue
  final Color focusRing; // focus-ring
  final TextStyle metricLarge;
  final TextStyle metricMedium;
  final TextStyle metricSmall;

  static final dark = EaTokens(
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
    metricLarge: _t('JetBrainsMono', 28, 32, FontWeight.w500, -0.01).copyWith(fontFeatures: const [FontFeature.tabularFigures()]).copyWith(color: EaColors.textPrimary),
    metricMedium: _t('JetBrainsMono', 16, 20, FontWeight.w500, 0).copyWith(fontFeatures: const [FontFeature.tabularFigures()]).copyWith(color: EaColors.textPrimary),
    metricSmall: _t('JetBrainsMono', 12, 16, FontWeight.w400, 0).copyWith(fontFeatures: const [FontFeature.tabularFigures()]).copyWith(color: EaColors.textPrimary),
  );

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
        provenanceLocalAccent: provenanceLocalAccent ?? this.provenanceLocalAccent,
        provenanceLocalContainer: provenanceLocalContainer ?? this.provenanceLocalContainer,
        provenanceCloud: provenanceCloud ?? this.provenanceCloud,
        provenanceCloudAccent: provenanceCloudAccent ?? this.provenanceCloudAccent,
        provenanceCloudContainer: provenanceCloudContainer ?? this.provenanceCloudContainer,
        privacyProtected: privacyProtected ?? this.privacyProtected,
        privacyProtectedContainer: privacyProtectedContainer ?? this.privacyProtectedContainer,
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
      provenanceLocalAccent: Color.lerp(provenanceLocalAccent, other.provenanceLocalAccent, t)!,
      provenanceLocalContainer: Color.lerp(provenanceLocalContainer, other.provenanceLocalContainer, t)!,
      provenanceCloud: Color.lerp(provenanceCloud, other.provenanceCloud, t)!,
      provenanceCloudAccent: Color.lerp(provenanceCloudAccent, other.provenanceCloudAccent, t)!,
      provenanceCloudContainer: Color.lerp(provenanceCloudContainer, other.provenanceCloudContainer, t)!,
      privacyProtected: Color.lerp(privacyProtected, other.privacyProtected, t)!,
      privacyProtectedContainer: Color.lerp(privacyProtectedContainer, other.privacyProtectedContainer, t)!,
      thermalNormal: Color.lerp(thermalNormal, other.thermalNormal, t)!,
      thermalWarm: Color.lerp(thermalWarm, other.thermalWarm, t)!,
      thermalWarmContainer: Color.lerp(thermalWarmContainer, other.thermalWarmContainer, t)!,
      thermalHot: Color.lerp(thermalHot, other.thermalHot, t)!,
      thermalHotContainer: Color.lerp(thermalHotContainer, other.thermalHotContainer, t)!,
      networkWifi: Color.lerp(networkWifi, other.networkWifi, t)!,
      networkCellular: Color.lerp(networkCellular, other.networkCellular, t)!,
      networkOffline: Color.lerp(networkOffline, other.networkOffline, t)!,
      modeNormal: Color.lerp(modeNormal, other.modeNormal, t)!,
      modeTest: Color.lerp(modeTest, other.modeTest, t)!,
      modeTestContainer: Color.lerp(modeTestContainer, other.modeTestContainer, t)!,
      success: Color.lerp(success, other.success, t)!,
      successContainer: Color.lerp(successContainer, other.successContainer, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningContainer: Color.lerp(warningContainer, other.warningContainer, t)!,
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

/// Thème de l'app : sombre uniquement.
ThemeData eaTheme() => ThemeData(
      useMaterial3: true,
      colorScheme: eaColorScheme,
      textTheme: eaTextTheme,
      scaffoldBackgroundColor: EaColors.bgBase,
      splashFactory: InkRipple.splashFactory, // ripple léger, pas InkSparkle (shader coûteux sur PowerVR GE8320)
      extensions: [EaTokens.dark],
    );

extension EaThemeX on BuildContext {
  EaTokens get ea => Theme.of(this).extension<EaTokens>()!;
}
