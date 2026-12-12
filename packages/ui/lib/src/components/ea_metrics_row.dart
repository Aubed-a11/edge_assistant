/// Tabular monospace metrics row (`1er mot`, `t/s`, total, optional server).
library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/src/l10n/generated/ea_localizations.dart';
import 'package:ui/src/theme/ea_formatters.dart';
import 'package:ui/src/theme/ea_theme.dart';

/// Displays inference metrics using JetBrains Mono tabular numerals.
class EaMetricsRow extends StatelessWidget {
  /// Creates an [EaMetricsRow].
  const new({
    required this.firstTokenMs,
    required this.tokensPerSecond,
    required this.totalMs,
    this.serverDurationMs,
    super.key,
  });

  /// Latency before the first token (`1er mot`), in milliseconds.
  final int firstTokenMs;

  /// Generation throughput in tokens per second (`t/s`).
  final double tokensPerSecond;

  /// Total end-to-end inference duration in milliseconds.
  final int totalMs;

  /// Optional cloud server compute duration in milliseconds.
  final int? serverDurationMs;

  @override
  Widget build(BuildContext context) {
    final l10n = EaLocalizations.of(context);
    return Wrap(
      spacing: EaSpace.s4,
      runSpacing: EaSpace.s2,
      children: [
        _MetricCell(
          label: l10n.metricFirstToken,
          value: EaFormatters.formatDuration(firstTokenMs),
        ),
        _MetricCell(
          label: l10n.metricThroughput,
          value: EaFormatters.formatTps(tokensPerSecond),
        ),
        _MetricCell(
          label: l10n.metricTotalLatency,
          value: EaFormatters.formatDuration(totalMs),
        ),
        if (serverDurationMs != null)
          _MetricCell(
            label: l10n.metricServerDuration,
            value: EaFormatters.formatDuration(serverDurationMs!),
          ),
      ],
    );
  }
}

class _MetricCell extends StatelessWidget {
  const new({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ea = context.ea;
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: EaSpace.s1 / 2),
        Text(value, style: ea.metricMedium),
      ],
    );
  }
}
