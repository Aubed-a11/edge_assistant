/// Bottom sheet detailing router trace and inference telemetry (US-A5).
library;

import 'package:domain/domain.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/src/components/ea_badge.dart';
import 'package:ui/src/components/ea_glass_card.dart';
import 'package:ui/src/components/ea_illustration.dart';
import 'package:ui/src/components/ea_metrics_row.dart';
import 'package:ui/src/l10n/generated/ea_localizations.dart';
import 'package:ui/src/theme/ea_formatters.dart';
import 'package:ui/src/theme/ea_theme.dart';

/// Opens the modal bottom sheet showing why an answer ran locally or cloud.
Future<void> showWhyLocalSheet(
  BuildContext context, {
  required Answer answer,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: EaSize.sheetMaxWidth),
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      barrierColor: Theme.of(context).colorScheme.scrim,
      elevation: 1,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(EaRadius.l)),
      ),
      builder: (_) => WhyLocalSheet(answer: answer),
    );

/// Bottom sheet displaying the router's evaluated rules and metrics.
class WhyLocalSheet extends StatelessWidget {
  /// Creates a [WhyLocalSheet] for [answer].
  const new({
    required this.answer,
    super.key,
  });

  /// Completed answer whose routing trace and metrics are inspected.
  final Answer answer;

  @override
  Widget build(BuildContext context) {
    final ea = context.ea;
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final l10n = EaLocalizations.of(context);
    final decision = answer.routeDecision;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          EaSpace.s5,
          EaSpace.s3,
          EaSpace.s5,
          EaSpace.s5 + bottomInset,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: EaSize.sheetHandleWidth,
                height: EaSize.sheetHandleHeight,
                decoration: BoxDecoration(
                  color: colors.outline,
                  borderRadius: BorderRadius.circular(EaRadius.pill),
                ),
              ),
            ),
            const SizedBox(height: EaSpace.s4),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: EaSpace.s2,
                runSpacing: EaSpace.s2,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    l10n.whyLocalSheetTitle,
                    style: textTheme.titleLarge,
                  ),
                  EaProvenanceBadge(
                    provenance: answer.provenance,
                    latencyMs: answer.totalMs,
                  ),
                ],
              ),
            ),
            if (decision.isPrivacyProtected) ...[
              const SizedBox(height: EaSpace.s3),
              Center(
                child: EaIllustration(
                  asset: EaIllustrationAsset.confidentialite,
                  title: l10n.privacyProtectedBadge,
                  subtitle: l10n.privacyProtectedDetails,
                  size: EaSize.illustrationS,
                ),
              ),
            ],
            const SizedBox(height: EaSpace.s4),
            EaGlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.whyLocalDecisiveRule,
                    style: textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: EaSpace.s1),
                  Text(
                    _ruleTitle(l10n, decision.decisiveRule),
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: EaSpace.s1),
                  Text(
                    decision.reason,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: EaSpace.s3),
                  Text(
                    l10n.whyLocalEvaluatedRules,
                    style: textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: EaSpace.s2),
                  for (final rule in decision.evaluatedRules)
                    Padding(
                      padding: const EdgeInsets.only(bottom: EaSpace.s1),
                      child: Row(
                        children: [
                          Icon(
                            rule == decision.decisiveRule
                                ? Symbols.check_circle_rounded
                                : Symbols.info_rounded,
                            size: EaSize.iconS,
                            color: rule == decision.decisiveRule
                                ? ea.provenanceLocal
                                : colors.onSurfaceVariant,
                            weight: 300,
                            grade: -25,
                            fill: 0,
                          ),
                          const SizedBox(width: EaSpace.s2),
                          Expanded(
                            child: Text(
                              _ruleTitle(l10n, rule),
                              style: textTheme.bodySmall?.copyWith(
                                color: rule == decision.decisiveRule
                                    ? colors.onSurface
                                    : colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: EaSpace.s4),
            EaGlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  EaMetricsRow(
                    firstTokenMs: answer.firstTokenMs,
                    tokensPerSecond: answer.tokensPerSecond,
                    totalMs: answer.totalMs,
                    serverDurationMs: answer.serverDurationMs,
                  ),
                  const SizedBox(height: EaSpace.s3),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.whyLocalBytesSent,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: EaSpace.s2),
                      Text(
                        EaFormatters.formatBytes(answer.bytesSentToCloud),
                        style: ea.metricMedium,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _ruleTitle(EaLocalizations l10n, RoutingRule rule) => switch (rule) {
        RoutingRule.privacy => l10n.whyLocalRulePrivacy,
        RoutingRule.testMode => l10n.whyLocalRuleTestMode,
        RoutingRule.availability => l10n.whyLocalRuleAvailability,
        RoutingRule.thermal => l10n.whyLocalRuleThermal,
        RoutingRule.complexity => l10n.whyLocalRuleComplexity,
        RoutingRule.defaultLocal => l10n.whyLocalRuleDefault,
      };
}
