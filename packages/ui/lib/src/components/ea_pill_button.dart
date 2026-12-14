/// Primary (white) and secondary (outlined) pill buttons with 48 dp target.
library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/src/theme/ea_theme.dart';

/// Visual hierarchy of an [EaPillButton].
enum EaPillButtonVariant {
  /// Single primary action per screen (`surface-inverse` white fill).
  primary,

  /// Secondary outlined action (`stroke-strong` 1 dp border).
  secondary,
}

/// Pill-shaped action button honoring the 48 dp minimum touch target.
class EaPillButton extends StatelessWidget {
  /// Creates an [EaPillButton].
  const new({
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = EaPillButtonVariant.primary,
    super.key,
  });

  /// Button text label.
  final String label;

  /// Tap callback; `null` renders the disabled state (`opacity-disabled`).
  final VoidCallback? onPressed;

  /// Optional leading Material Symbols Rounded icon.
  final IconData? icon;

  /// Primary or secondary visual style.
  final EaPillButtonVariant variant;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final enabled = onPressed != null;

    final (bgColor, fgColor, border) = switch (variant) {
      EaPillButtonVariant.primary => (
          colors.inverseSurface,
          colors.onInverseSurface,
          null,
        ),
      EaPillButtonVariant.secondary => (
          Colors.transparent,
          colors.onSurface,
          Border.all(color: colors.outline),
        ),
    };

    final radius = BorderRadius.circular(EaRadius.pill);

    return Opacity(
      opacity: enabled ? 1 : EaOpacity.disabled,
      child: Material(
        color: bgColor,
        borderRadius: radius,
        child: InkWell(
          onTap: onPressed,
          borderRadius: radius,
          splashFactory: InkRipple.splashFactory,
          child: Container(
            constraints: const BoxConstraints(minHeight: EaSize.touch),
            padding: const EdgeInsets.symmetric(horizontal: EaSpace.s6),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: border,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    size: EaSize.iconS,
                    color: fgColor,
                    weight: 300,
                    grade: -25,
                    fill: 0,
                  ),
                  const SizedBox(width: EaSpace.s2),
                ],
                Flexible(
                  child: Text(
                    label,
                    style: textTheme.labelLarge?.copyWith(color: fgColor),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
