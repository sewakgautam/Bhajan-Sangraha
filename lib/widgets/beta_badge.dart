import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

/// A small "Beta" pill, for a module whose content is still being checked.
///
/// Gita Gyan wears one. Its Sanskrit is machine-extracted from a printed
/// edition and most of its verses have no Nepali meaning written yet, so
/// the honest thing is to say so where a reader will see it rather than
/// have them find a mistake in scripture and conclude the app is careless.
///
/// Sized off the text theme rather than fixed, so it does not turn into a
/// clipped sliver at large font settings.
class BetaBadge extends StatelessWidget {
  const BetaBadge({super.key, this.color});

  /// Defaults to the Gita module's gold. Passed in when a different module
  /// borrows the badge, so the pill matches whatever it is sitting next to.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final tint = color ?? theme.colorScheme.tertiary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tint.withValues(alpha: 0.45)),
      ),
      child: Text(
        l10n.betaBadge,
        style: theme.textTheme.labelSmall?.copyWith(
          color: tint,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
          height: 1.1,
        ),
      ),
    );
  }
}
