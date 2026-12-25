import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/gita_chapter.dart';
import '../models/gita_quote.dart';
import '../services/bhajan_features.dart';
import '../services/hive_service.dart';
import '../services/usage_tracker.dart';
import '../theme/app_theme.dart';
import '../utils/app_dates.dart';
import '../widgets/action_feedback.dart';
import '../widgets/beta_badge.dart';
import '../widgets/branded_app_bar_title.dart';
import 'gita_verse_screen.dart';

/// A chapter of the Gita and the verses of it this app holds.
class GitaChapterGroup {
  const GitaChapterGroup({required this.chapter, required this.quotes});

  /// 1–18, or 0 for verses whose chapter was never set in the corpus.
  final int chapter;
  final List<GitaQuote> quotes;

  bool get isNumbered => GitaChapters.isValid(chapter);

  /// The chapter's title: whatever the corpus says, else the built-in
  /// colophon title, else — for the unnumbered bucket — nothing, and the
  /// caller supplies a heading.
  String? title(String languageCode) {
    for (final q in quotes) {
      final name = q.chapterName?.trim();
      if (name != null && name.isNotEmpty) return name;
    }
    return GitaChapters.named(chapter, languageCode);
  }
}

/// Groups verses into chapters, in reading order within each.
///
/// Shared by this screen and the home screen, which needs the same ordering
/// to hand the verse screen a chapter to swipe through.
List<GitaChapterGroup> groupGitaByChapter(List<GitaQuote> quotes) {
  final byChapter = <int, List<GitaQuote>>{};
  for (final q in quotes) {
    final key = GitaChapters.isValid(q.chapter) ? q.chapter : 0;
    byChapter.putIfAbsent(key, () => []).add(q);
  }
  for (final list in byChapter.values) {
    list.sort((a, b) {
      final byVerse = a.verse.compareTo(b.verse);
      return byVerse != 0 ? byVerse : a.number.compareTo(b.number);
    });
  }
  final chapters = byChapter.keys.toList()..sort();
  // The unnumbered bucket last, not first: 0 sorts to the front and a
  // leftovers section above chapter one would be an odd way to open the
  // Bhagavad Gita.
  if (chapters.remove(0)) chapters.add(0);
  return [
    for (final c in chapters)
      GitaChapterGroup(chapter: c, quotes: byChapter[c]!),
  ];
}

/// The verse [quoteId], with the rest of its chapter to swipe through. The
/// chapter list if that verse is not on this phone.
Widget gitaScreenAt(String quoteId) {
  for (final group in groupGitaByChapter(
    HiveService.instance.getGitaQuotes(),
  )) {
    final index = group.quotes.indexWhere((q) => q.id == quoteId);
    if (index >= 0) {
      return GitaVerseScreen(quotes: group.quotes, initialIndex: index);
    }
  }
  return const GitaQuotesScreen();
}

/// Gita Gyan: the eighteen chapters, each opening into its verses.
///
/// This used to be one flat list of every verse in the corpus — fine at a
/// few dozen, unusable as the import fills out, since the Gita is read and
/// referred to by अध्याय and श्लोक and a single scroll offers no way to
/// reach either. Chapters first, then verses, then the verse in full.
class GitaQuotesScreen extends StatefulWidget {
  const GitaQuotesScreen({super.key});

  @override
  State<GitaQuotesScreen> createState() => _GitaQuotesScreenState();
}

class _GitaQuotesScreenState extends State<GitaQuotesScreen> {
  @override
  void initState() {
    super.initState();
    UsageTracker.track(BhajanFeatures.gitaOpen);
  }

  List<GitaChapterGroup> get _groups =>
      groupGitaByChapter(HiveService.instance.getGitaQuotes());

  Future<void> _onRefresh() async {
    await refreshCorpus(context);
    if (!mounted) return;
    setState(() {});
  }

  void _openChapter(GitaChapterGroup group) {
    UsageTracker.track(BhajanFeatures.gitaChapterOpen);
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => GitaChapterScreen(group: group)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final dev = AppTheme.devanagariTextTheme(Theme.of(context).textTheme);
    final groups = _groups;

    return Scaffold(
      appBar: AppBar(
        title: BrandedAppBarTitle(
          title: l10n.quotesScreenTitle,
          style: dev.headlineSmall,
        ),
        // Beta, said in the app bar rather than buried: the Sanskrit here
        // is machine-extracted and most verses have no Nepali meaning yet.
        // Somebody who meets a mistake in scripture should already know
        // this module is still being checked.
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 14),
            child: Center(child: BetaBadge()),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _onRefresh,
        child: groups.isEmpty
            ? ListView(
                children: [
                  const SizedBox(height: 120),
                  Center(child: Text(l10n.noQuotesYet)),
                ],
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                // One extra row at the top: the beta note.
                itemCount: groups.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  if (i == 0) return const _BetaNote();
                  final group = groups[i - 1];
                  return _ChapterCard(
                    group: group,
                    onTap: () => _openChapter(group),
                  );
                },
              ),
      ),
    );
  }
}

/// Why this module is badged beta, in one sentence.
///
/// Above the chapters rather than at the end of the scroll: an eighteen-card
/// list means the bottom is somewhere most people never reach, and a caveat
/// nobody reads is not a caveat.
class _BetaNote extends StatelessWidget {
  const _BetaNote();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 17,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.gitaBetaNote,
              style: AppTheme.devanagariTextTheme(theme.textTheme).bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChapterCard extends StatelessWidget {
  const _ChapterCard({required this.group, required this.onTap});

  final GitaChapterGroup group;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locale = Localizations.localeOf(context);
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);

    final title = group.title(locale.languageCode) ?? l10n.gitaOtherVerses;

    return Material(
      color: scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: scheme.tertiary.withValues(alpha: 0.28)),
          ),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              // The chapter number, large, in the reader's own digits. It
              // is how anybody actually finds a chapter — by number, not
              // by title.
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: scheme.tertiary.withValues(alpha: 0.16),
                ),
                child: Text(
                  group.isNumbered
                      ? AppDates.number(group.chapter, locale)
                      : '•',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.tertiary,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (group.isNumbered)
                      Text(
                        l10n.gitaChapter(
                          AppDates.number(group.chapter, locale),
                        ),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          letterSpacing: 0.8,
                        ),
                      ),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: dev.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.gitaVerseCount(
                        AppDates.number(group.quotes.length, locale),
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

/// The verses of one chapter.
///
/// A row per verse rather than the full text of each: a chapter runs to
/// seventy-eight verses, and the point of this level is to let somebody
/// reach श्लोक ४७ without reading the forty-six before it.
class GitaChapterScreen extends StatelessWidget {
  const GitaChapterScreen({super.key, required this.group});

  final GitaChapterGroup group;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locale = Localizations.localeOf(context);
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);
    final title = group.title(locale.languageCode) ?? l10n.gitaOtherVerses;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (group.isNumbered)
              Text(
                l10n.gitaChapter(AppDates.number(group.chapter, locale)),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: dev.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        itemCount: group.quotes.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, i) {
          final q = group.quotes[i];
          // The opening line only. Sanskrit verses are two or four lines
          // and the first is enough to recognise one you are looking for.
          final opening = q.textDevanagari.trim().split('\n').first.trim();
          final meaning = q.meaningDevanagari?.trim() ?? '';

          return Material(
            color: scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(14),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                UsageTracker.track(BhajanFeatures.gitaVerseOpen);
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        GitaVerseScreen(quotes: group.quotes, initialIndex: i),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.gitaVerseLabel(
                              AppDates.number(q.verseSpan, locale),
                            ),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.tertiary,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            opening,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: dev.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (meaning.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              meaning,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: dev.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
