/// Semantic status, provenance, thermal, network, and mode pill badges.
///
/// Color never conveys meaning alone: every badge pairs an icon with text.
library;

import 'package:domain/domain.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/src/l10n/generated/ea_localizations.dart';
import 'package:ui/src/theme/ea_formatters.dart';
import 'package:ui/src/theme/ea_theme.dart';

/// Semantic status variant for [EaStatusBadge].
enum EaStatusKind {
  /// Positive completion (`success`, teal-green).
  success,

  /// Non-thermal warning (`warning`, neutral light text + triangle icon).
  warning,

  /// Failure (`error`, coral).
  error,
}

/// Generic compact pill badge with mandatory icon + text label.
class EaBadge extends StatelessWidget {
  /// Creates an [EaBadge].
  const new({
    required this.icon,
    required this.label,
    required this.foregroundColor,
    this.backgroundColor,
    this.borderColor,
    this.metricText,
    super.key,
  });

  /// Leading icon from Material Symbols Rounded.
  final IconData icon;

  /// Short French label describing the meaning.
  final String label;

  /// Foreground color applied to icon and label.
  final Color foregroundColor;

  /// Optional container background color.
  final Color? backgroundColor;

  /// Optional 1 dp border color.
  final Color? borderColor;

  /// Optional tabular monospace metric appended after `label`.
  final String? metricText;

  @override
  Widget build(BuildContext context) {
    final ea = context.ea;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      constraints: const BoxConstraints(minHeight: EaSize.badgeHeight),
      padding: const EdgeInsets.symmetric(horizontal: EaSpace.s2),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(EaRadius.pill),
        border: borderColor == null ? null : Border.all(color: borderColor!),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: EaSize.iconS,
            color: foregroundColor,
            weight: 300,
            grade: -25,
            fill: 0,
          ),
          const SizedBox(width: EaSpace.s1),
          Flexible(
            child: Text(
              label,
              style: textTheme.labelMedium?.copyWith(color: foregroundColor),
            ),
          ),
          if (metricText != null) ...[
            const SizedBox(width: EaSpace.s1),
            Text(
              '· $metricText',
              style: ea.metricSmall.copyWith(color: foregroundColor),
            ),
          ],
        ],
      ),
    );
  }
}

/// Displays response or classification [Provenance] (Local / Cloud / Fallback).
class EaProvenanceBadge extends StatelessWidget {
  /// Creates an [EaProvenanceBadge].
  const new({
    required this.provenance,
    this.latencyMs,
    super.key,
  });

  /// Execution provenance of the output.
  final Provenance provenance;

  /// Optional latency in milliseconds rendered in tabular monospace.
  final int? latencyMs;

  @override
  Widget build(BuildContext context) {
    final ea = context.ea;
    final l10n = EaLocalizations.of(context);
    final metric =
        latencyMs == null ? null : EaFormatters.formatDuration(latencyMs!);

    return switch (provenance) {
      Provenance.local => EaBadge(
          icon: Symbols.memory_rounded,
          label: l10n.provenanceLocal,
          foregroundColor: ea.provenanceLocal,
          backgroundColor: ea.provenanceLocalContainer,
          metricText: metric,
        ),
      Provenance.cloud => EaBadge(
          icon: Symbols.cloud_rounded,
          label: l10n.provenanceCloud,
          foregroundColor: ea.provenanceCloud,
          backgroundColor: ea.provenanceCloudContainer,
          metricText: metric,
        ),
      Provenance.fallback => EaBadge(
          icon: Symbols.memory_rounded,
          label: l10n.provenanceFallback,
          foregroundColor: ea.provenanceLocal,
          backgroundColor: ea.provenanceLocalContainer,
          metricText: metric,
        ),
    };
  }
}

/// Displays the « Gardé en local » privacy lock badge (US-A3).
class EaPrivacyBadge extends StatelessWidget {
  /// Creates an [EaPrivacyBadge].
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final ea = context.ea;
    final l10n = EaLocalizations.of(context);
    return EaBadge(
      icon: Symbols.lock_rounded,
      label: l10n.privacyProtectedBadge,
      foregroundColor: ea.privacyProtected,
      backgroundColor: ea.privacyProtectedContainer,
    );
  }
}

/// Displays device thermal status; yellow amber is strictly reserved for warm.
class EaThermalBadge extends StatelessWidget {
  /// Creates an [EaThermalBadge].
  const new({
    required this.thermal,
    super.key,
  });

  /// Current thermal state.
  final ThermalState thermal;

  @override
  Widget build(BuildContext context) {
    final ea = context.ea;
    final l10n = EaLocalizations.of(context);

    return switch (thermal) {
      ThermalState.normal => EaBadge(
          icon: Symbols.thermostat_rounded,
          label: l10n.thermalNormal,
          foregroundColor: ea.thermalNormal,
          borderColor: ea.strokeStrong,
        ),
      ThermalState.warm => EaBadge(
          icon: Symbols.thermostat_rounded,
          label: l10n.thermalWarm,
          foregroundColor: ea.thermalWarm,
          backgroundColor: ea.thermalWarmContainer,
        ),
      ThermalState.hot => EaBadge(
          icon: Symbols.thermostat_rounded,
          label: l10n.thermalHot,
          foregroundColor: ea.thermalHot,
          backgroundColor: ea.thermalHotContainer,
        ),
    };
  }
}

/// Displays neutral network connectivity status without alarming colors.
class EaNetworkBadge extends StatelessWidget {
  /// Creates an [EaNetworkBadge].
  const new({
    required this.network,
    super.key,
  });

  /// Current network connectivity.
  final NetworkType network;

  @override
  Widget build(BuildContext context) {
    final ea = context.ea;
    final l10n = EaLocalizations.of(context);

    return switch (network) {
      NetworkType.wifi => EaBadge(
          icon: Symbols.wifi_rounded,
          label: l10n.networkWifi,
          foregroundColor: ea.networkWifi,
          borderColor: ea.strokeStrong,
        ),
      NetworkType.cellular => EaBadge(
          icon: Symbols.signal_cellular_alt_rounded,
          label: l10n.networkCellular,
          foregroundColor: ea.networkCellular,
          borderColor: ea.strokeStrong,
        ),
      NetworkType.offline => EaBadge(
          icon: Symbols.wifi_off_rounded,
          label: l10n.networkOffline,
          foregroundColor: ea.networkOffline,
          borderColor: ea.strokeStrong,
        ),
    };
  }
}

/// Displays active mode (`Test` in lab green `#8fe38a`, `Normal` neutral).
class EaModeBadge extends StatelessWidget {
  /// Creates an [EaModeBadge].
  const new({
    required this.mode,
    super.key,
  });

  /// Operating mode.
  final AppMode mode;

  @override
  Widget build(BuildContext context) {
    final ea = context.ea;
    final l10n = EaLocalizations.of(context);

    return switch (mode) {
      AppMode.normal => EaBadge(
          icon: Symbols.science_rounded,
          label: l10n.modeNormal,
          foregroundColor: ea.modeNormal,
          borderColor: ea.strokeStrong,
        ),
      AppMode.test => EaBadge(
          icon: Symbols.science_rounded,
          label: l10n.modeTest,
          foregroundColor: ea.modeTest,
          backgroundColor: ea.modeTestContainer,
        ),
    };
  }
}

/// Displays semantic outcome status (`success`, neutral `warning`, or `error`).
class EaStatusBadge extends StatelessWidget {
  /// Creates an [EaStatusBadge].
  const new({
    required this.kind,
    required this.label,
    super.key,
  });

  /// Semantic status variant.
  final EaStatusKind kind;

  /// French description of the status.
  final String label;

  @override
  Widget build(BuildContext context) {
    final ea = context.ea;
    final colors = Theme.of(context).colorScheme;

    return switch (kind) {
      EaStatusKind.success => EaBadge(
          icon: Symbols.check_circle_rounded,
          label: label,
          foregroundColor: ea.success,
          backgroundColor: ea.successContainer,
        ),
      EaStatusKind.warning => EaBadge(
          icon: Symbols.warning_rounded,
          label: label,
          foregroundColor: ea.warning,
          backgroundColor: ea.warningContainer,
        ),
      EaStatusKind.error => EaBadge(
          icon: Symbols.error_rounded,
          label: label,
          foregroundColor: colors.error,
          backgroundColor: colors.errorContainer,
        ),
    };
  }
}
