/// Root two-tab navigation shell hosting Assistant and Vision screens.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/src/components/ea_bottom_nav.dart';
import 'package:ui/src/screens/assistant_screen.dart';
import 'package:ui/src/screens/vision_screen.dart';
import 'package:ui/src/state/ea_providers.dart';

/// Top-level shell combining [AssistantScreen], [VisionScreen], &
/// [EaBottomNav].
class EdgeAssistantShell extends ConsumerWidget {
  /// Creates an [EdgeAssistantShell].
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeTab = ref.watch(activeTabProvider);
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      body: IndexedStack(
        index: activeTab.index,
        children: [
          AssistantScreen(isKeyboardOpenOverride: keyboardOpen),
          const VisionScreen(),
        ],
      ),
      bottomNavigationBar: keyboardOpen
          ? null
          : EaBottomNav(
              activeTab: activeTab,
              onSelectTab: (tab) =>
                  ref.read(activeTabProvider.notifier).select(tab),
            ),
    );
  }
}
