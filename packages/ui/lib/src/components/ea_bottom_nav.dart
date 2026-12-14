/// Two-tab bottom navigation bar (Assistant and Vision, section 4).
library;

import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/src/l10n/generated/ea_localizations.dart';
import 'package:ui/src/theme/ea_theme.dart';

/// Top-level navigation tabs for Edge Assistant MVP (section 4).
enum EaNavTab {
  /// Voice & text assistant tab.
  assistant,

  /// Image classification tab.
  vision,
}

/// Bottom navigation bar with opaque `surface-raised` background.
class EaBottomNav extends StatelessWidget {
  /// Creates an [EaBottomNav].
  const new({
    required this.activeTab,
    required this.onSelectTab,
    super.key,
  });

  /// Currently selected tab.
  final EaNavTab activeTab;

  /// Callback invoked when the user taps a tab.
  final ValueChanged<EaNavTab> onSelectTab;

  @override
  Widget build(BuildContext context) {
    final ea = context.ea;
    final colors = Theme.of(context).colorScheme;
    final l10n = EaLocalizations.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Material(
      color: colors.surfaceContainer,
      elevation: 1,
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: ea.strokeHairline),
          ),
        ),
        padding: EdgeInsets.only(bottom: bottomInset),
        constraints: BoxConstraints(minHeight: EaSize.nav + bottomInset),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: EaSize.contentMaxWidth),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _NavItem(
                  icon: Symbols.graphic_eq_rounded,
                  label: l10n.tabAssistant,
                  selected: activeTab == EaNavTab.assistant,
                  onTap: () => onSelectTab(EaNavTab.assistant),
                ),
                _NavItem(
                  icon: Symbols.center_focus_strong_rounded,
                  label: l10n.tabVision,
                  selected: activeTab == EaNavTab.vision,
                  onTap: () => onSelectTab(EaNavTab.vision),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const new({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final fg = selected ? colors.onSecondaryContainer : colors.onSurfaceVariant;

    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        label: label,
        child: InkWell(
          onTap: onTap,
          splashFactory: InkRipple.splashFactory,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: EaSize.nav - EaSize.stroke,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedContainer(
                  duration: EaMotion.base,
                  curve: EaMotion.standard,
                  width: EaSize.navIndicatorWidth,
                  height: EaSize.navIndicatorHeight,
                  decoration: BoxDecoration(
                    color: selected
                        ? colors.secondaryContainer
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(EaRadius.pill),
                  ),
                  child: Icon(
                    icon,
                    size: EaSize.iconL,
                    color: fg,
                    weight: 300,
                    grade: -25,
                    fill: 0,
                  ),
                ),
                const SizedBox(height: EaSpace.s1),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelMedium?.copyWith(color: fg),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
