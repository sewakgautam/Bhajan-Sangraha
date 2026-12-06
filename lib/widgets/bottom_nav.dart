import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

/// The five tabs.
///
/// Outlined when idle, filled when selected — the Material 3 idiom, and the
/// only cue besides the indicator that works for someone who cannot easily
/// tell the accent colour apart from the surface.
///
/// What changed, and why:
///
///  - **भजन** gained a tab. The bhajan library was the home screen, so the
///    app opened into one module with no sign the others existed.
///  - **गृह** is now a dashboard of module cards rather than that list.
///  - **बुकमार्क** is a bookmark, not a star. A star means "rate" or
///    "favourite" to most people; this feature saves a bhajan to come back
///    to, which is what a bookmark means everywhere else.
///  - **गीता** lost its slot to भजन and moved into थप. It was the
///    least-used of the five and the one that cost the least to demote.
///  - **सेटिङ** became **थप**, because it is no longer only settings.
///
/// Five is the ceiling. `NavigationBar` crowds past that, and a good share
/// of the people using this app are elderly. When पूजा ships it takes a
/// slot rather than adding one — see docs/product/home-and-nav-redesign.md.
class BottomNav extends StatelessWidget {
  const BottomNav({super.key, required this.currentIndex, required this.onTap});

  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return NavigationBar(
      selectedIndex: currentIndex,
      onDestinationSelected: onTap,
      destinations: [
        NavigationDestination(
          icon: const Icon(Icons.home_outlined),
          selectedIcon: const Icon(Icons.home),
          label: l10n.navHome,
        ),
        NavigationDestination(
          icon: const Icon(Icons.lyrics_outlined),
          selectedIcon: const Icon(Icons.lyrics),
          label: l10n.navBhajans,
        ),
        NavigationDestination(
          icon: const Icon(Icons.bookmark_border),
          selectedIcon: const Icon(Icons.bookmark),
          label: l10n.navBookmarks,
        ),
        NavigationDestination(
          icon: const Icon(Icons.groups_outlined),
          selectedIcon: const Icon(Icons.groups),
          label: l10n.mandaliNavLabel,
        ),
        NavigationDestination(
          icon: const Icon(Icons.more_horiz_outlined),
          selectedIcon: const Icon(Icons.more_horiz),
          label: l10n.navMore,
        ),
      ],
    );
  }
}
