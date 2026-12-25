import 'package:flutter/material.dart';

import '../models/devotional_text.dart';
import '../theme/app_theme.dart';
import 'bookmark_button.dart';

class BhajanCard extends StatelessWidget {
  const BhajanCard({
    super.key,
    required this.bhajan,
    required this.categoryLabel,
    required this.onTap,
    this.isBookmarked,
    this.onBookmarkToggle,
  });

  /// Typed as the shared interface so the same card lists a bhajan or a
  /// shlok — search returns both. Everything it draws (number, titles, the
  /// video marker) is on [DevotionalText]; the one thing that is not is the
  /// label beside the number, which the caller supplies: a bhajan's
  /// category, a shlok's deity.
  final DevotionalText bhajan;
  final String categoryLabel;
  final VoidCallback onTap;
  final bool? isBookmarked;
  final VoidCallback? onBookmarkToggle;

  @override
  Widget build(BuildContext context) => LibraryCard(
    leading: Text('${bhajan.number}'),
    title: bhajan.titleDevanagari,
    subtitle: bhajan.titleRoman,
    label: categoryLabel,
    hasVideo: bhajan.youtubeUrl?.isNotEmpty ?? false,
    isBookmarked: isBookmarked,
    onBookmarkToggle: onBookmarkToggle,
    onTap: onTap,
  );
}

/// One row of a list of texts, of any kind.
class LibraryCard extends StatelessWidget {
  const LibraryCard({
    super.key,
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.label,
    required this.onTap,
    this.hasVideo = false,
    this.isBookmarked,
    this.onBookmarkToggle,
  });

  /// In the circle: a number or an icon.
  final Widget leading;
  final String title;
  final String subtitle;

  /// What sort of text it is, beside the subtitle.
  final String label;
  final VoidCallback onTap;
  final bool hasVideo;
  final bool? isBookmarked;
  final VoidCallback? onBookmarkToggle;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final devanagariTextTheme =
        AppTheme.devanagariTextTheme(Theme.of(context).textTheme);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colorScheme.primaryContainer,
                  border: Border.all(color: colorScheme.tertiary.withValues(alpha: 0.4), width: 1.25),
                ),
                child: IconTheme.merge(
                  data: IconThemeData(color: colorScheme.onPrimaryContainer),
                  child: DefaultTextStyle.merge(
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                    child: leading,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: devanagariTextTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ),
                        Text(
                          '  •  ',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                        ),
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: colorScheme.secondary,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                        if (hasVideo) ...[
                          const SizedBox(width: 6),
                          Icon(Icons.smart_display_outlined,
                              size: 14, color: colorScheme.secondary),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (onBookmarkToggle != null) ...[
                const SizedBox(width: 4),
                BookmarkButton(
                  isBookmarked: isBookmarked ?? false,
                  onPressed: onBookmarkToggle!,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
