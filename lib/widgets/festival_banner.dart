import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/festival.dart';

class FestivalBanner extends StatelessWidget {
  const FestivalBanner({
    super.key,
    required this.festival,
    required this.festivalName,
    required this.categoryLabel,
    required this.onTap,
    required this.onDismiss,
  });

  final Festival festival;
  final String festivalName;
  final String categoryLabel;
  final VoidCallback onTap;

  /// Takes the card off the home screen for this festival.
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colorScheme.tertiaryContainer, colorScheme.primaryContainer],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.tertiary.withValues(alpha: 0.16)),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colorScheme.tertiary.withValues(alpha: 0.12),
                ),
                child: Icon(
                  Icons.celebration_outlined,
                  size: 19,
                  color: colorScheme.onTertiaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      festival.isObservance
                          ? l10n.festivalObservance(festivalName)
                          : l10n.festivalGreeting(festivalName),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: colorScheme.onTertiaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    Text(
                      l10n.festivalCta(categoryLabel).trim(),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colorScheme.onTertiaryContainer,
                          ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onDismiss,
                tooltip: l10n.festivalHide,
                icon: const Icon(Icons.close_rounded, size: 20),
                color: colorScheme.onTertiaryContainer,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
