/// Animated 128 dp voice orb adhering to strict PowerVR GPU/CPU frame budgets.
library;

import 'dart:math' as math;

import 'package:domain/domain.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/src/l10n/generated/ea_localizations.dart';
import 'package:ui/src/theme/ea_theme.dart';

/// Operating phase controlling `EaVoiceOrb` visuals and FPS budget.
enum EaOrbPhase {
  /// Idle: 60 fps subtle breathing rotation.
  idle,

  /// Listening: 60 fps audio-reactive points (`<= 64`).
  listening,

  /// Generating: simplified animation throttled to `<= 30 fps`.
  generating,

  /// Test mode: strictly static (`0 fps`) to keep measurements clean.
  testMode,

  /// Error: desaturated static ring (`0 fps`).
  error,
}

/// Interactive 128 dp voice orb using a pre-rendered PNG glow sprite.
///
/// Enforces the design system motion budget:
/// - `idle` / `listening`: `60 fps`
/// - `generating`: `<= 30 fps`, simplified (no per-dot wave calculation)
/// - `testMode` / `error` / `reduceMotion` / system disable animations: `0 fps`
class EaVoiceOrb extends StatefulWidget {
  /// Creates an [EaVoiceOrb].
  const new({
    required this.phase,
    this.provenance = Provenance.local,
    this.amplitude = 0,
    this.reduceMotion = false,
    this.diameter = EaSize.orb,
    this.showLabel = true,
    this.onTap,
    this.statusLabel,
    super.key,
  });

  /// Current interaction phase.
  final EaOrbPhase phase;

  /// Active provenance tinting the orb ring (`local` vs `cloud`).
  final Provenance provenance;

  /// Normalized microphone input amplitude in `[0.0, 1.0]`.
  final double amplitude;

  /// User preference disabling orb motion.
  final bool reduceMotion;

  /// Outer orb diameter in dp (defaults to `EaSize.orb` = 128 dp).
  final double diameter;

  /// Whether to display the phase caption below the orb.
  final bool showLabel;

  /// Tap callback triggering push-to-talk or retry.
  final VoidCallback? onTap;

  /// Optional explicit label below the orb; defaults to localized phase label.
  final String? statusLabel;

  @override
  State<EaVoiceOrb> createState() => _EaVoiceOrbState();
}

class _EaVoiceOrbState extends State<EaVoiceOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  double _displayProgress = 0;
  DateTime _lastFrameTime = DateTime.fromMillisecondsSinceEpoch(0);

  bool get _shouldBeStatic =>
      widget.reduceMotion ||
      MediaQuery.disableAnimationsOf(context) ||
      widget.phase == EaOrbPhase.testMode ||
      widget.phase == EaOrbPhase.error;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..addListener(_onTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimationState();
  }

  @override
  void didUpdateWidget(covariant EaVoiceOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimationState();
  }

  void _syncAnimationState() {
    if (_shouldBeStatic) {
      if (_controller.isAnimating) {
        _controller.stop();
      }
      _displayProgress = 0;
      return;
    }
    if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  void _onTick() {
    if (!mounted || _shouldBeStatic) return;
    if (widget.phase == EaOrbPhase.generating) {
      final now = DateTime.now();
      final minIntervalMs = (1000 / EaMotion.fpsGenerating).ceil();
      if (now.difference(_lastFrameTime).inMilliseconds < minIntervalMs) {
        return;
      }
      _lastFrameTime = now;
    }
    setState(() {
      _displayProgress = _controller.value;
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ea = context.ea;
    final l10n = EaLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;

    final effectiveLabel = widget.statusLabel ??
        switch (widget.phase) {
          EaOrbPhase.idle => l10n.orbIdle,
          EaOrbPhase.listening => l10n.orbListening,
          EaOrbPhase.generating => l10n.orbGenerating,
          EaOrbPhase.testMode => l10n.orbTestMode,
          EaOrbPhase.error => l10n.orbError,
        };

    final (coreColor, rimColor) = switch (widget.phase) {
      EaOrbPhase.error => (EaColors.textDisabled, EaColors.textDisabled),
      _ when widget.provenance == Provenance.cloud => (
          ea.provenanceCloud,
          ea.provenanceCloudAccent,
        ),
      _ => (ea.haloViolet, ea.provenanceLocalAccent),
    };

    final angle = _displayProgress * math.pi * 2;
    final amp = widget.phase == EaOrbPhase.listening
        ? widget.amplitude.clamp(0.0, 1.0)
        : 0.0;
    final scale = _shouldBeStatic
        ? 1.0
        : (widget.phase == EaOrbPhase.generating
            ? 1.0 + 0.03 * math.sin(angle)
            : 1.0 + 0.04 * math.sin(angle) + 0.06 * amp);
    final spriteOpacity = widget.phase == EaOrbPhase.error
        ? EaOpacity.disabled
        : (widget.phase == EaOrbPhase.generating
            ? 0.72 + 0.12 * math.cos(angle)
            : 0.92);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: widget.onTap != null,
          label: effectiveLabel,
          child: RepaintBoundary(
            child: InkResponse(
              onTap: widget.onTap,
              radius: widget.diameter / 2,
              splashFactory: InkRipple.splashFactory,
              child: SizedBox(
                width: widget.diameter,
                height: widget.diameter,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Opacity(
                      opacity: spriteOpacity,
                      child: Transform.scale(
                        scale: scale,
                        child: Transform.rotate(
                          angle: angle,
                          child: Image.asset(
                            'assets/sprites/orb_glow.png',
                            package: 'ui',
                            width: widget.diameter,
                            height: widget.diameter,
                            cacheWidth: 256,
                            excludeFromSemantics: true,
                          ),
                        ),
                      ),
                    ),
                    CustomPaint(
                      size: Size.square(widget.diameter),
                      painter: _OrbPainter(
                        coreColor: coreColor,
                        rimColor: rimColor,
                        dotColor: colors.onSurface,
                        phase: widget.phase,
                        amplitude: amp,
                        progress: _displayProgress,
                      ),
                    ),
                    Icon(
                      widget.phase == EaOrbPhase.listening
                          ? Symbols.graphic_eq_rounded
                          : (widget.phase == EaOrbPhase.error
                              ? Symbols.error_rounded
                              : Symbols.mic_rounded),
                      size: EaSize.iconL,
                      color: colors.onSurface,
                      weight: 300,
                      grade: -25,
                      fill: 0,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (widget.showLabel) ...[
          SizedBox(
            height: widget.diameter < EaSize.orb ? EaSpace.s2 : EaSpace.s3,
          ),
          Text(
            effectiveLabel,
            style: textTheme.labelMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}

class _OrbPainter extends CustomPainter {
  const new({
    required this.coreColor,
    required this.rimColor,
    required this.dotColor,
    required this.phase,
    required this.amplitude,
    required this.progress,
  });

  final Color coreColor;
  final Color rimColor;
  final Color dotColor;
  final EaOrbPhase phase;
  final double amplitude;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final ringRadius = size.width * 0.43;

    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..shader = SweepGradient(
        colors: [rimColor, coreColor, rimColor],
        transform: GradientRotation(progress * math.pi * 2),
      ).createShader(Rect.fromCircle(center: center, radius: ringRadius));

    canvas.drawCircle(center, ringRadius, ringPaint);

    // During generation, omit per-dot computations to preserve CPU/GPU budget.
    if (phase == EaOrbPhase.generating) return;

    const dotRadius = EaSize.orbDotDiameter / 2;
    final dotPaint = Paint()..style = PaintingStyle.fill;
    const count = EaSize.orbDotCount;

    for (var i = 0; i < count; i++) {
      final theta = (i / count) * math.pi * 2 + progress * math.pi * 2;
      final wave = phase == EaOrbPhase.listening
          ? math.sin(i * 0.7 + progress * math.pi * 6) * (4.0 * amplitude + 1.5)
          : 0.0;
      final r = size.width * 0.34 + (i % 4) * 1.8 + wave;
      final opacity = EaOpacity.orbDotMin +
          (1 - EaOpacity.orbDotMin) * math.sin((i / (count - 1)) * math.pi);
      dotPaint.color = dotColor.withValues(alpha: opacity.clamp(0.0, 1.0));
      final dx = center.dx + math.cos(theta) * r;
      final dy = center.dy + math.sin(theta) * r;
      canvas.drawCircle(Offset(dx, dy), dotRadius, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _OrbPainter oldDelegate) =>
      oldDelegate.coreColor != coreColor ||
      oldDelegate.rimColor != rimColor ||
      oldDelegate.dotColor != dotColor ||
      oldDelegate.phase != phase ||
      oldDelegate.amplitude != amplitude ||
      oldDelegate.progress != progress;
}
