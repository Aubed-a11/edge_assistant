import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

void main() {
  group('EaTheme and EaTokens', () {
    test('exposes dark Material 3 theme without InkSparkle', () {
      final theme = eaTheme();
      expect(theme.brightness, equals(Brightness.dark));
      expect(theme.scaffoldBackgroundColor, equals(EaColors.bgBase));
      expect(theme.splashFactory, equals(InkRipple.splashFactory));
      expect(theme.extension<EaTokens>(), isNotNull);
    });

    test('EaTokens supports copyWith and lerp', () {
      final dark = EaTokens.dark;
      final copied = dark.copyWith(provenanceLocal: EaColors.brand);
      expect(copied.provenanceLocal, equals(EaColors.brand));
      expect(copied.provenanceCloud, equals(dark.provenanceCloud));

      expect(dark.lerp(null, 0.5), same(dark));
      final mid = dark.lerp(copied, 0.5);
      expect(
        mid.provenanceLocal,
        equals(Color.lerp(dark.provenanceLocal, copied.provenanceLocal, 0.5)),
      );
    });

    test(
      'EaFormatters formats French units with narrow non-breaking space',
      () {
      expect(EaFormatters.formatDuration(42), equals('42\u202Fms'));
      expect(EaFormatters.formatDuration(2412), equals('2,4\u202Fs'));
      expect(EaFormatters.formatTps(5.73), equals('5,7\u202Ft/s'));
      expect(EaFormatters.formatPercent(0.924), equals('92\u202F%'));
      expect(EaFormatters.formatBytes(0), equals('0\u202Fo'));
    });
  });
}
