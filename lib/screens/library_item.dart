import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/bhajan.dart';
import '../models/devotional_text.dart';
import '../models/gita_quote.dart';
import '../models/mantra.dart';
import '../models/puja.dart';
import '../models/shlok.dart';
import '../services/bookmark_service.dart';
import '../services/hive_service.dart';
import '../utils/app_dates.dart';
import '../widgets/bhajan_card.dart';
import 'bhajan_detail_screen.dart';
import 'gita_quotes_screen.dart';
import 'mantra_detail_screen.dart';
import 'mantra_list_screen.dart' show mantraDeityIcon;
import 'puja_detail_screen.dart';
import 'puja_list_screen.dart' show pujaIcon;
import 'shlok_list_screen.dart' show shlokDeityLabel;

/// Anything that can be searched for or saved: one row of the search results
/// or of the bookmarks, whichever collection it came from.
sealed class LibraryItem {
  const LibraryItem();

  /// What a bookmark of this is stored under.
  String get key;
}

/// A bhajan or a shlok: the two share a reader, and swiping in it goes on to
/// the next one in the same list.
class TextItem extends LibraryItem {
  const TextItem(this.text);
  final DevotionalText text;
  @override
  String get key => text.id;
}

class MantraItem extends LibraryItem {
  const MantraItem(this.mantra);
  final Mantra mantra;
  @override
  String get key => BookmarkService.mantraKey(mantra.id);
}

class PujaItem extends LibraryItem {
  const PujaItem(this.puja);
  final Puja puja;
  @override
  String get key => BookmarkService.pujaKey(puja.id);
}

class GitaItem extends LibraryItem {
  const GitaItem(this.quote);
  final GitaQuote quote;
  @override
  String get key => BookmarkService.gitaKey(quote.id);
}

/// Everything on the phone by bookmark key, bhajans and shloks aside: those
/// have cached maps of their own in HiveService.
Map<String, LibraryItem> otherItemsByKey() {
  final hive = HiveService.instance;
  return {
    for (final item in <LibraryItem>[
      ...hive.getMantras().map(MantraItem.new),
      ...hive.getPujas().map(PujaItem.new),
      ...hive.getGitaQuotes().map(GitaItem.new),
    ])
      item.key: item,
  };
}

class LibraryItemCard extends StatelessWidget {
  const LibraryItemCard({
    super.key,
    required this.items,
    required this.index,
    this.isBookmarked,
    this.onBookmarkToggle,
  });

  /// The whole list, because the reader swipes through it.
  final List<LibraryItem> items;
  final int index;
  final bool? isBookmarked;
  final VoidCallback? onBookmarkToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    final item = items[index];
    void open(Widget Function() page) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page()));

    switch (item) {
      case TextItem(:final text):
        return BhajanCard(
          bhajan: text,
          // A bhajan is labelled by its category, a shlok by its deity.
          categoryLabel: switch (text) {
            Shlok(deity: final d) => shlokDeityLabel(d),
            Bhajan(category: final c) => _category(c, locale),
            _ => '',
          },
          isBookmarked: isBookmarked,
          onBookmarkToggle: onBookmarkToggle,
          onTap: () {
            final texts = [
              for (final i in items)
                if (i is TextItem) i.text,
            ];
            open(
              () => BhajanDetailScreen(
                bhajans: texts,
                initialIndex: texts.indexOf(text),
                kind: text is Shlok ? TextKind.shlok : TextKind.bhajan,
              ),
            );
          },
        );
      case MantraItem(:final mantra):
        return LibraryCard(
          leading: Icon(mantraDeityIcon(mantra.deity), size: 19),
          title: mantra.titleDevanagari,
          subtitle: mantra.titleRoman,
          label: l10n.kindMantra,
          hasVideo: mantra.hasVideo,
          isBookmarked: isBookmarked,
          onBookmarkToggle: onBookmarkToggle,
          onTap: () => open(() => MantraDetailScreen(mantra: mantra)),
        );
      case PujaItem(:final puja):
        return LibraryCard(
          leading: Icon(pujaIcon(puja.icon), size: 19),
          title: puja.nameDevanagari,
          subtitle: puja.subtitleDevanagari,
          label: l10n.kindPuja,
          isBookmarked: isBookmarked,
          onBookmarkToggle: onBookmarkToggle,
          onTap: () => open(() => PujaDetailScreen(puja: puja)),
        );
      case GitaItem(:final quote):
        return LibraryCard(
          leading: const Icon(Icons.auto_stories_rounded, size: 19),
          title: quote.textDevanagari.trim().split('\n').first,
          subtitle: [
            l10n.gitaChapter(AppDates.number(quote.chapter, locale)),
            l10n.gitaVerseLabel(AppDates.number(quote.verseSpan, locale)),
          ].join(', '),
          label: l10n.kindGita,
          isBookmarked: isBookmarked,
          onBookmarkToggle: onBookmarkToggle,
          onTap: () => open(() => gitaScreenAt(quote.id)),
        );
    }
  }

  static String _category(String id, Locale locale) {
    final category = HiveService.instance.categoriesById()[id];
    if (category == null) return id;
    return locale.languageCode == 'ne'
        ? category.nameDevanagari
        : category.nameEnglish;
  }
}
