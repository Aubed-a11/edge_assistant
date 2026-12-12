/// Glassmorphic card surface using 85% solid fill and a 1 dp hairline border.
library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/src/theme/ea_theme.dart';

/// Elevated-looking translucent card without `BackdropFilter` (GPU budget).
class EaGlassCard extends StatelessWidget {
  /// Creates an [EaGlassCard].
  const new({
    required this.child,
    this.padding = const EdgeInsets.all(EaSpace.s4),
    this.borderRadius = EaRadius.m,
    this.onTap,
    super.key,
  });

  /// Inner widget content placed on the solid 85% glass fill.
  final Widget child;

  /// Inner padding defaulting to `space-4` (`16 dp`).
  final EdgeInsetsGeometry padding;

  /// Corner radius defaulting to `radius-m` (`20 dp`).
  final double borderRadius;

  /// Optional tap callback using lightweight [InkRipple].
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ea = context.ea;
    final radius = BorderRadius.circular(borderRadius);
    final shape = RoundedRectangleBorder(
      borderRadius: radius,
      side: BorderSide(color: ea.strokeHairline),
    );

    final content = Padding(padding: padding, child: child);

    return Material(
      color: ea.surfaceGlass,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? content
          : InkWell(
              onTap: onTap,
              customBorder: shape,
              splashFactory: InkRipple.splashFactory,
              child: content,
            ),
    );
  }
}
