/// Top compact status strip showing network, thermal, sync, mode & settings.
library;

import 'package:domain/domain.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/src/l10n/generated/ea_localizations.dart';
import 'package:ui/src/theme/ea_theme.dart';

/// Top pill status bar rendered on Assistant and Vision screens.
class EaStatusStrip extends StatelessWidget {
  /// Creates an [EaStatusStrip].
  const new({
    required this.deviceState,
    required this.mode,
    required this.pendingSyncCount,
    required this.onOpenSettings,
    super.key,
  });

  /// Latest device network and thermal state.
  final DeviceState deviceState;

  /// Active operating mode (`normal` or `test`).
  final AppMode mode;

  /// Number of measurements waiting in the outbox.
  final int pendingSyncCount;

  /// Opens the settings bottom sheet.
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final ea = context.ea;
    final textTheme = Theme.of(context).textTheme;
    final l10n = EaLocalizations.of(context);

    final (netIcon, netLabel, netColor) = switch (deviceState.network) {
      NetworkType.wifi => (
          Symbols.wifi_rounded,
          l10n.networkWifi,
          ea.networkWifi,
        ),
      NetworkType.cellular => (
          Symbols.signal_cellular_alt_rounded,
          l10n.networkCellular,
          ea.networkCellular,
        ),
      NetworkType.offline => (
          Symbols.wifi_off_rounded,
          l10n.networkOffline,
          ea.networkOffline,
        ),
    };

    final (thermLabel, thermColor) = switch (deviceState.thermal) {
      ThermalState.normal => (l10n.thermalNormal, ea.thermalNormal),
      ThermalState.warm => (l10n.thermalWarm, ea.thermalWarm),
      ThermalState.hot => (l10n.thermalHot, ea.thermalHot),
    };

    final itemGap = (pendingSyncCount > 0 && mode == AppMode.test)
        ? EaSpace.s1
        : EaSpace.s2;

    return Container(
      constraints: const BoxConstraints(minHeight: EaSize.statusStrip),
      padding: const EdgeInsets.only(left: EaSpace.s3),
      decoration: BoxDecoration(
        color: ea.surfaceGlass,
        borderRadius: BorderRadius.circular(EaRadius.pill),
        border: Border.all(color: ea.strokeHairline),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _StripItem(
                    icon: netIcon,
                    label: netLabel,
                    color: netColor,
                    style: textTheme.labelSmall,
                  ),
                  SizedBox(width: itemGap),
                  _StripItem(
                    icon: Symbols.thermostat_rounded,
                    label: thermLabel,
                    color: thermColor,
                    style: textTheme.labelSmall,
                  ),
                  if (pendingSyncCount > 0) ...[
                    SizedBox(width: itemGap),
                    _StripItem(
                      icon: Symbols.sync_rounded,
                      label: l10n.statusPendingSync(pendingSyncCount),
                      color: ea.info,
                      style: textTheme.labelSmall,
                    ),
                  ],
                  if (mode == AppMode.test) ...[
                    SizedBox(width: itemGap),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: EaSpace.s2,
                        vertical: EaSpace.s1 / 2,
                      ),
                      decoration: BoxDecoration(
                        color: ea.modeTestContainer,
                        borderRadius: BorderRadius.circular(EaRadius.pill),
                      ),
                      child: _StripItem(
                        icon: Symbols.science_rounded,
                        label: l10n.modeTest,
                        color: ea.modeTest,
                        style: textTheme.labelSmall,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Tooltip(
            message: l10n.settingsOpenTooltip,
            child: Semantics(
              button: true,
              label: l10n.settingsOpenTooltip,
              child: InkResponse(
                onTap: onOpenSettings,
                radius: EaSize.touch / 2,
                splashFactory: InkRipple.splashFactory,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: EaSize.touch,
                    minHeight: EaSize.statusStrip - (EaSize.stroke * 2),
                  ),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Icon(
                      Symbols.settings_rounded,
                      size: EaSize.iconM,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      weight: 300,
                      grade: -25,
                      fill: 0,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StripItem extends StatelessWidget {
  const new({
    required this.icon,
    required this.label,
    required this.color,
    required this.style,
  });

  final IconData icon;
  final String label;
  final Color color;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: EaSize.iconS,
          color: color,
          weight: 300,
          grade: -25,
          fill: 0,
        ),
        const SizedBox(width: EaSpace.s1),
        Text(
          label,
          style: style?.copyWith(color: color),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
