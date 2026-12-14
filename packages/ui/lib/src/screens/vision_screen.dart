/// Image classification screen wired to `ClassifyImage` & `VisionPort`.
library;

import 'dart:async';

import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/src/components/ea_badge.dart';
import 'package:ui/src/components/ea_glass_card.dart';
import 'package:ui/src/components/ea_halo_background.dart';
import 'package:ui/src/components/ea_illustration.dart';
import 'package:ui/src/components/ea_pill_button.dart';
import 'package:ui/src/components/ea_status_strip.dart';
import 'package:ui/src/l10n/generated/ea_localizations.dart';
import 'package:ui/src/screens/settings_sheet.dart';
import 'package:ui/src/state/ea_providers.dart';
import 'package:ui/src/state/vision_controller.dart';
import 'package:ui/src/theme/ea_formatters.dart';
import 'package:ui/src/theme/ea_theme.dart';

/// Vision tab classifying a photo on-device or via cloud (US-V1, US-V2).
class VisionScreen extends ConsumerWidget {
  /// Creates a [VisionScreen].
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ea = context.ea;
    final l10n = EaLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final state = ref.watch(visionControllerProvider);
    final controller = ref.read(visionControllerProvider.notifier);
    final deviceState = ref.watch(deviceStateControllerProvider);
    final config = ref.watch(configControllerProvider);
    final pendingSync = ref.watch(pendingOutboxCountProvider);
    final hasNativePicker = ref.watch(visionImagePickerProvider) != null;
    final isDemoVision = ref.watch(isDemoVisionPortProvider);
    final isOffline = deviceState.network == NetworkType.offline;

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
              if (isDemoVision) ...[
                const SizedBox(height: EaSpace.s2),
                EaGlassCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: EaSpace.s3,
                    vertical: EaSpace.s2,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.visionDemoPortNotice,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (isOffline) ...[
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
                          l10n.visionOfflineNotice,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (deviceState.thermal == ThermalState.hot) ...[
                          EaIllustration(
                            asset: EaIllustrationAsset.thermiqueChaud,
                            title: l10n.settingsThermalHotTitle,
                            size: EaSize.illustrationS,
                          ),
                          const SizedBox(height: EaSpace.s4),
                        ],
                        if (state.failure != null)
                          EaGlassCard(
                            child: Column(
                              children: [
                                EaIllustration(
                                  asset: EaIllustrationAsset.erreur,
                                  title: state.failure!.message,
                                  size: EaSize.illustrationS,
                                ),
                              ],
                            ),
                          )
                        else if (state.lastLabel != null)
                          _VisionResultCard(
                            label: state.lastLabel!,
                            image: state.lastImage,
                          )
                        else
                          EaIllustration(
                            asset: EaIllustrationAsset.vision,
                            title: l10n.visionEmptyTitle,
                            subtitle: l10n.visionEmptySubtitle,
                          ),
                        const SizedBox(height: EaSpace.s4),
                        EaGlassCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: EaSpace.s4,
                            vertical: EaSpace.s2,
                          ),
                          child: SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              l10n.visionPreferCloudLabel,
                              style: textTheme.bodyMedium,
                            ),
                            value: !isOffline && state.preferCloud,
                            onChanged: isOffline
                                ? null
                                : (val) => controller.setPreferCloud(
                                      value: val,
                                    ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: EaSpace.s3),
              Wrap(
                spacing: EaSpace.s2,
                runSpacing: EaSpace.s2,
                alignment: WrapAlignment.center,
                children: [
                  EaPillButton(
                    label: state.isClassifying
                        ? l10n.visionLoadingLabel
                        : l10n.actionClassifyPhoto,
                    icon: Symbols.photo_camera_rounded,
                    onPressed: state.isClassifying
                        ? null
                        : () => unawaited(controller.classify()),
                  ),
                  if (hasNativePicker)
                    EaPillButton(
                      label: l10n.actionPickGallery,
                      icon: Symbols.photo_library_rounded,
                      variant: EaPillButtonVariant.secondary,
                      onPressed: state.isClassifying
                          ? null
                          : () => unawaited(
                                controller.classify(
                                  null,
                                  VisionImageSource.gallery,
                                ),
                              ),
                    ),
                ],
              ),
              const SizedBox(height: EaSpace.s4),
              if (state.lastLabel?.serverDurationMs != null) ...[
                Text(
                  '${l10n.metricServerDuration} : '
                  '${EaFormatters.formatDuration(
                    state.lastLabel!.serverDurationMs!,
                  )}',
                  style: ea.metricSmall.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: EaSpace.s2),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _VisionResultCard extends StatelessWidget {
  const new({
    required this.label,
    this.image,
  });

  final ImageLabel label;
  final ImageBytes? image;

  @override
  Widget build(BuildContext context) {
    final ea = context.ea;
    final l10n = EaLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final showThumbnail = image != null && image!.bytes.length > 32;

    return EaGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showThumbnail) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(EaRadius.s),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxHeight: EaSize.visionThumbnailMaxHeight,
                ),
                child: Image.memory(
                  image!.bytes,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
            const SizedBox(height: EaSpace.s3),
          ],
          Row(
            children: [
              Expanded(
                child: Text(label.label, style: textTheme.headlineSmall),
              ),
              EaProvenanceBadge(
                provenance: label.provenance,
                latencyMs: label.latencyMs,
              ),
            ],
          ),
          const SizedBox(height: EaSpace.s4),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.visionConfidenceLabel,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      EaFormatters.formatPercent(label.confidence),
                      style: ea.metricLarge,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    l10n.visionLatencyLabel,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    EaFormatters.formatDuration(label.latencyMs),
                    style: ea.metricMedium,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: EaSpace.s3),
          Text(
            '${l10n.visionModelLabel} · ${label.modelName}',
            style: textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
