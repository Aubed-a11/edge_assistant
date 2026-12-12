/// Primary voice & text assistant screen (US-A1 to US-A7, US-T2).
library;

import 'dart:async';

import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/src/components/ea_badge.dart';
import 'package:ui/src/components/ea_glass_card.dart';
import 'package:ui/src/components/ea_halo_background.dart';
import 'package:ui/src/components/ea_icon_tile.dart';
import 'package:ui/src/components/ea_illustration.dart';
import 'package:ui/src/components/ea_pill_button.dart';
import 'package:ui/src/components/ea_status_strip.dart';
import 'package:ui/src/components/ea_voice_orb.dart';
import 'package:ui/src/l10n/generated/ea_localizations.dart';
import 'package:ui/src/screens/settings_sheet.dart';
import 'package:ui/src/screens/why_local_sheet.dart';
import 'package:ui/src/state/assistant_controller.dart';
import 'package:ui/src/state/ea_providers.dart';
import 'package:ui/src/theme/ea_theme.dart';

/// Main assistant tab displaying conversation cards, voice orb, and controls.
class AssistantScreen extends ConsumerStatefulWidget {
  /// Creates an [AssistantScreen].
  const new({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final TextEditingController _inputController = TextEditingController();

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  void _sendInput() {
    final text = _inputController.text;
    if (text.trim().isEmpty) return;
    _inputController.clear();
    unawaited(ref.read(assistantControllerProvider.notifier).submitText(text));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = EaLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final state = ref.watch(assistantControllerProvider);
    final controller = ref.read(assistantControllerProvider.notifier);
    final deviceState = ref.watch(deviceStateControllerProvider);
    final config = ref.watch(configControllerProvider);
    final pendingSync = ref.watch(pendingOutboxCountProvider);

    final isBusy =
        state.phase == EaOrbPhase.generating ||
        state.phase == EaOrbPhase.listening;

    return EaHaloBackground(
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: EaSpace.s4),
          child: Column(
            children: [
              const SizedBox(height: EaSpace.s3),
              EaStatusStrip(
                deviceState: deviceState,
                mode: config.mode,
                pendingSyncCount: pendingSync,
                onOpenSettings: () => unawaited(showSettingsSheet(context)),
              ),
              if (!state.isModelLoaded) ...[
                const SizedBox(height: EaSpace.s2),
                EaGlassCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: EaSpace.s3,
                    vertical: EaSpace.s2,
                  ),
                  child: Row(
                    children: [
                      EaStatusBadge(
                        kind: EaStatusKind.warning,
                        label: l10n.statusModelLoading,
                      ),
                    ],
                  ),
                ),
              ],
              if (deviceState.network == NetworkType.offline) ...[
                const SizedBox(height: EaSpace.s2),
                EaGlassCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: EaSpace.s3,
                    vertical: EaSpace.s2,
                  ),
                  child: Row(
                    children: [
                      EaNetworkBadge(network: deviceState.network),
                      const SizedBox(width: EaSpace.s2),
                      Expanded(
                        child: Text(
                          l10n.statusOfflineNotice,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (state.statusBanner != null) ...[
                const SizedBox(height: EaSpace.s2),
                EaGlassCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: EaSpace.s3,
                    vertical: EaSpace.s2,
                  ),
                  child: Row(
                    children: [
                      EaStatusBadge(
                        kind: EaStatusKind.success,
                        label: state.statusBanner!,
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: EaSpace.s3),
              Expanded(
                child: state.entries.isEmpty
                    ? _EmptyAssistantView(
                        onQuickPrompt: controller.submitText,
                      )
                    : ListView.separated(
                        itemCount: state.entries.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: EaSpace.s3),
                        itemBuilder: (context, index) => _EntryBubble(
                          key: ValueKey(state.entries[index].id),
                          entry: state.entries[index],
                        ),
                      ),
              ),
              if (state.liveTranscript.isNotEmpty) ...[
                const SizedBox(height: EaSpace.s2),
                EaGlassCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: EaSpace.s3,
                    vertical: EaSpace.s2,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      state.liveTranscript,
                      style: textTheme.bodyLarge,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: EaSpace.s3),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputController,
                      enabled: !isBusy,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendInput(),
                      style: textTheme.bodyMedium,
                      decoration: InputDecoration(
                        hintText: l10n.assistantInputHint,
                        filled: true,
                        fillColor: colors.surfaceContainerLow,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: EaSpace.s4,
                          vertical: EaSpace.s3,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(EaRadius.pill),
                          borderSide: BorderSide(color: colors.outlineVariant),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(EaRadius.pill),
                          borderSide: BorderSide(color: colors.outlineVariant),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: EaSpace.s2),
                  EaIconTile(
                    icon: Symbols.send_rounded,
                    semanticLabel: l10n.actionSend,
                    onTap: isBusy ? null : _sendInput,
                  ),
                ],
              ),
              const SizedBox(height: EaSpace.s3),
              EaVoiceOrb(
                phase: state.phase,
                provenance: state.activeProvenance,
                reduceMotion: config.reduceMotion,
                onTap: controller.toggleVoice,
              ),
              if (isBusy) ...[
                const SizedBox(height: EaSpace.s2),
                EaPillButton(
                  label: l10n.actionCancel,
                  icon: Symbols.close_rounded,
                  variant: EaPillButtonVariant.secondary,
                  onPressed: controller.cancelActive,
                ),
              ],
              const SizedBox(height: EaSpace.s3),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyAssistantView extends StatelessWidget {
  const new({required this.onQuickPrompt});

  final ValueChanged<String> onQuickPrompt;

  @override
  Widget build(BuildContext context) {
    final l10n = EaLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final prompts = [
      l10n.quickPromptEdge,
      l10n.quickPromptCommand,
      l10n.quickPromptPrivacy,
    ];

    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            EaIllustration(
              asset: EaIllustrationAsset.profilMateriel,
              title: l10n.assistantEmptyTitle,
              subtitle: l10n.assistantEmptySubtitle,
              size: EaSize.illustrationS,
            ),
            const SizedBox(height: EaSpace.s4),
            Wrap(
              spacing: EaSpace.s2,
              runSpacing: EaSpace.s2,
              alignment: WrapAlignment.center,
              children: [
                for (final prompt in prompts)
                  InkWell(
                    onTap: () => onQuickPrompt(prompt),
                    borderRadius: BorderRadius.circular(EaRadius.pill),
                    splashFactory: InkRipple.splashFactory,
                    child: Container(
                      height: EaSize.tagHeight,
                      padding: const EdgeInsets.symmetric(
                        horizontal: EaSpace.s3,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(EaRadius.pill),
                        border: Border.all(color: colors.outline),
                      ),
                      child: Center(
                        widthFactor: 1,
                        child: Text(prompt, style: textTheme.labelMedium),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EntryBubble extends StatelessWidget {
  const new({
    required this.entry,
    super.key,
  });

  final ConversationEntry entry;

  @override
  Widget build(BuildContext context) {
    final l10n = EaLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    switch (entry.kind) {
      case AssistantEntryKind.userUtterance:
        return Align(
          alignment: Alignment.centerRight,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: EaSize.userBubbleMaxWidth,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: EaSpace.s4,
                vertical: EaSpace.s3,
              ),
              decoration: BoxDecoration(
                color: colors.surfaceContainer,
                borderRadius: BorderRadius.circular(EaRadius.m),
              ),
              child: Text(entry.text, style: textTheme.bodyMedium),
            ),
          ),
        );
      case AssistantEntryKind.assistantAnswer:
        final answer = entry.answer;
        final isPrivacy = entry.routeDecision?.isPrivacyProtected ?? false;
        return EaGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.text.isEmpty ? '…' : entry.text,
                style: textTheme.bodyLarge,
              ),
              const SizedBox(height: EaSpace.s3),
              Wrap(
                spacing: EaSpace.s2,
                runSpacing: EaSpace.s2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (entry.provenance != null)
                    EaProvenanceBadge(
                      provenance: entry.provenance!,
                      latencyMs: answer?.firstTokenMs,
                    ),
                  if (isPrivacy) const EaPrivacyBadge(),
                  if (answer != null)
                    InkWell(
                      onTap: () => unawaited(
                        showWhyLocalSheet(context, answer: answer),
                      ),
                      borderRadius: BorderRadius.circular(EaRadius.pill),
                      splashFactory: InkRipple.splashFactory,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: EaSpace.s2,
                          vertical: EaSpace.s1,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Symbols.info_rounded,
                              size: EaSize.iconS,
                              color: colors.onSurfaceVariant,
                              weight: 300,
                              grade: -25,
                              fill: 0,
                            ),
                            const SizedBox(width: EaSpace.s1),
                            Text(
                              l10n.actionWhyLocal,
                              style: textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      case AssistantEntryKind.commandResult:
        return EaGlassCard(
          child: Row(
            children: [
              const EaIconTile(icon: Symbols.tune_rounded),
              const SizedBox(width: EaSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    EaStatusBadge(
                      kind: EaStatusKind.success,
                      label: l10n.commandExecutedLabel,
                    ),
                    const SizedBox(height: EaSpace.s1),
                    Text(entry.text, style: textTheme.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
        );
      case AssistantEntryKind.errorNotice:
        return EaGlassCard(
          child: Row(
            children: [
              Expanded(
                child: EaStatusBadge(
                  kind: EaStatusKind.error,
                  label: entry.text,
                ),
              ),
            ],
          ),
        );
    }
  }
}
