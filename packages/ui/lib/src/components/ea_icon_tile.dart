/// Rounded 40 dp square icon tile with 1 dp hairline and 2 dp focus ring.
library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/src/theme/ea_theme.dart';

/// Square 40 dp container tile used for commands, settings, and actions.
class EaIconTile extends StatelessWidget {
  /// Creates an [EaIconTile].
  const new({
    required this.icon,
    this.onTap,
    this.semanticLabel,
    this.focused = false,
    this.foregroundColor,
    super.key,
  });

  /// Material Symbols Rounded icon rendered inside the tile.
  final IconData icon;

  /// Optional tap callback.
  final VoidCallback? onTap;

  /// Optional accessibility label.
  final String? semanticLabel;

  /// Whether to render the solid 2 dp `focus-ring` outline.
  final bool focused;

  /// Optional icon color override; defaults to `text-primary`.
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final ea = context.ea;
    final colors = Theme.of(context).colorScheme;
    final fg = foregroundColor ?? colors.onSurface;
    final radius = BorderRadius.circular(EaRadius.s);

    final tile = Container(
      width: EaSize.iconTile,
      height: EaSize.iconTile,
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: radius,
        border: Border.all(
          color: focused ? ea.focusRing : ea.strokeHairline,
          width: focused ? EaSize.focus : EaSize.stroke,
        ),
      ),
      child: Icon(
        icon,
        size: EaSize.iconM,
        color: fg,
        weight: 300,
        grade: -25,
        fill: 0,
      ),
    );

    final interactive = onTap == null
        ? tile
        : InkResponse(
            onTap: onTap,
            radius: EaSize.touch / 2,
            splashFactory: InkRipple.splashFactory,
            child: SizedBox(
              width: EaSize.touch,
              height: EaSize.touch,
              child: Center(child: tile),
            ),
          );

    if (semanticLabel == null) return interactive;
    return Semantics(
      button: onTap != null,
      label: semanticLabel,
      child: interactive,
    );
  }
}
