/// Static pre-computed radial halo background avoiding per-frame GPU blur.
library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/src/theme/ea_theme.dart';

/// Screen background featuring static violet, magenta, and blue halos.
///
/// Uses static [RadialGradient] layers inside a [RepaintBoundary] so zero
/// shader work occurs during LLM inference.
class EaHaloBackground extends StatelessWidget {
  /// Creates an [EaHaloBackground] wrapping [child].
  const new({
    required this.child,
    super.key,
  });

  /// Screen content rendered above the static halos.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ea = context.ea;
    final colors = Theme.of(context).colorScheme;

    return ColoredBox(
      color: colors.surface,
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, 0.56),
                  radius: 0.72,
                  colors: [
                    ea.haloViolet.withValues(alpha: EaOpacity.haloViolet),
                    colors.surface.withValues(alpha: 0),
                  ],
                ),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(-0.4, 0.76),
                    radius: 0.55,
                    colors: [
                      ea.haloMagenta.withValues(alpha: EaOpacity.haloAccent),
                      colors.surface.withValues(alpha: 0),
                    ],
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0.4, 0.8),
                      radius: 0.6,
                      colors: [
                        ea.haloBlue.withValues(alpha: EaOpacity.haloAccent),
                        colors.surface.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}
