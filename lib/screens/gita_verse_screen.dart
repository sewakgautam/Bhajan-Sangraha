import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/app_localizations.dart';
import '../models/gita_chapter.dart';
import '../models/gita_quote.dart';
import '../services/bhajan_features.dart';
import '../services/bookmark_service.dart';
import '../services/usage_tracker.dart';
import '../theme/app_theme.dart';
import '../utils/app_dates.dart';
import '../widgets/beta_badge.dart';
import '../widgets/save_button.dart';

/// One verse, in full.
///
/// The home card and the chapter list both show a verse in a few lines, and
/// a few lines of Sanskrit with no idea who is speaking is not something a
/// reader can do much with. This screen is the answer to "what is this
/// actually saying": whose voice it is in, the verse, how it is pronounced,
/// what it means in Nepali, and — where the corpus has one — a longer
/// explanation.
///
/// Verses can be swiped through, so reading on through a chapter does not
/// mean going back to the list between each one.
class GitaVerseScreen extends StatefulWidget {
  const GitaVerseScreen({
    super.key,
    required this.quotes,
    required this.initialIndex,
  });

  /// The verses in reading order. A single-element list is fine — that is
  /// what the home card passes.
  final List<GitaQuote> quotes;
  final int initialIndex;

  @override
  State<GitaVerseScreen> createState() => _GitaVerseScreenState();
}

class _GitaVerseScreenState extends State<GitaVerseScreen> {
  late final PageController _pages = PageController(
    initialPage: widget.initialIndex,
  );
  late int _index = widget.initialIndex;

  @override
  void initState() {
    super.initState();
    UsageTracker.track(BhajanFeatures.gitaVerseOpen);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  GitaQuote get _quote => widget.quotes[_index];

  /// Plain text of the verse, for the clipboard and the share sheet.
  ///
  /// Deliberately NOT including the explanation: it can run long, and a
  /// verse pasted into a chat thread with three paragraphs of commentary
  /// after it is not what anybody meant to send.
  String _asText(AppLocalizations l10n) {
    final q = _quote;
    return [
      q.textDevanagari.trim(),
      if ((q.textRoman ?? '').trim().isNotEmpty) q.textRoman!.trim(),
      if ((q.meaningDevanagari ?? '').trim().isNotEmpty) ...[
        '',
        q.meaningDevanagari!.trim(),
      ],
      '',
      _reference(l10n, Localizations.localeOf(context).languageCode),
    ].join('\n');
  }

  /// "गीता — अध्याय २, श्लोक ४७". Built rather than taken from
  /// [GitaQuote.chapterVerse] so it names what the numbers mean; the stored
  /// string is bare digits, which is fine on a badge and cryptic in prose.
  String _reference(AppLocalizations l10n, String languageCode) {
    final q = _quote;
    final locale = Localizations.localeOf(context);
    if (!GitaChapters.isValid(q.chapter)) {
      return q.chapterVerse ?? '';
    }
    final chapter = l10n.gitaChapter(AppDates.number(q.chapter, locale));
    final verse = l10n.gitaVerseLabel(AppDates.number(q.verseSpan, locale));
    return '$chapter, $verse';
  }

  void _copy(AppLocalizations l10n) {
    Clipboard.setData(ClipboardData(text: _asText(l10n)));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.quoteCopied(_quote.chapterVerse ?? '')),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  void _share(AppLocalizations l10n) {
    UsageTracker.track(BhajanFeatures.gitaVerseShare);
    Share.share(_asText(l10n));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _reference(l10n, Localizations.localeOf(context).languageCode),
          style: AppTheme.devanagariTextTheme(
            theme.textTheme,
          ).titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        actions: [
          SaveButton(bookmarkKey: BookmarkService.gitaKey(_quote.id)),
          IconButton(
            tooltip: l10n.copyTooltip,
            icon: const Icon(Icons.copy_rounded),
            onPressed: () => _copy(l10n),
          ),
          IconButton(
            tooltip: l10n.shareTooltip,
            icon: const Icon(Icons.share_rounded),
            onPressed: () => _share(l10n),
          ),
        ],
      ),
      body: PageView.builder(
        controller: _pages,
        itemCount: widget.quotes.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (context, i) => _VerseBody(quote: widget.quotes[i]),
      ),
    );
  }
}

/// Who is speaking, in a sentence.
///
/// The Gita is a dialogue and most of this app's readers meet it as loose
/// quotations, which is exactly how a line of Arjuna's panic ends up
/// circulating as though the Lord had said it. Naming the speaker is the
/// cheapest thing this screen can do to stop that.
String? _speakerLine(AppLocalizations l10n, GitaQuote quote) =>
    switch (quote.speaker) {
      GitaSpeaker.krishna => l10n.gitaSpeakerKrishna,
      GitaSpeaker.arjuna => l10n.gitaSpeakerArjuna,
      GitaSpeaker.sanjaya => l10n.gitaSpeakerSanjaya,
      GitaSpeaker.dhritarashtra => l10n.gitaSpeakerDhritarashtra,
      _ => null,
    };

IconData _speakerIcon(GitaQuote quote) => switch (quote.speaker) {
  GitaSpeaker.krishna => Icons.auto_awesome_rounded,
  GitaSpeaker.arjuna => Icons.person_rounded,
  _ => Icons.record_voice_over_rounded,
};

class _VerseBody extends StatelessWidget {
  const _VerseBody({required this.quote});

  final GitaQuote quote;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locale = Localizations.localeOf(context);
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);

    final chapterTitle = quote.chapterName?.trim().isNotEmpty == true
        ? quote.chapterName!.trim()
        : GitaChapters.named(quote.chapter, locale.languageCode);
    final speaker = _speakerLine(l10n, quote);
    final meaning = quote.meaningDevanagari?.trim() ?? '';
    final roman = quote.textRoman?.trim() ?? '';
    final explanation = quote.explanation?.trim() ?? '';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        // The badge travels with the verse, not just the chapter list: this is
        // the screen where a wrong character would be read, and it can be
        // arrived at straight from the home card.
        Row(
          children: [
            Expanded(
              child: Text(
                chapterTitle ?? '',
                style: dev.titleSmall?.copyWith(
                  color: scheme.tertiary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const BetaBadge(),
          ],
        ),

        // The speaker, above the verse rather than below it: it is the
        // frame you read the verse inside, so arriving at it afterwards is
        // arriving too late.
        if (speaker != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: scheme.tertiary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(_speakerIcon(quote), size: 18, color: scheme.tertiary),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    speaker,
                    style: dev.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 16),
        // The verse itself, on the card the rest of the page hangs off.
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                scheme.tertiary.withValues(alpha: 0.16),
                scheme.primary.withValues(alpha: 0.07),
              ],
            ),
            border: Border.all(color: scheme.tertiary.withValues(alpha: 0.35)),
          ),
          child: Text(
            quote.textDevanagari.trim(),
            style: dev.titleMedium?.copyWith(
              height: 1.8,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),

        if (roman.isNotEmpty) ...[
          const SizedBox(height: 22),
          _SectionLabel(l10n.gitaSectionTransliteration),
          const SizedBox(height: 6),
          Text(
            roman,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontStyle: FontStyle.italic,
              height: 1.6,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],

        const SizedBox(height: 22),
        _SectionLabel(l10n.gitaSectionMeaning),
        const SizedBox(height: 6),
        // An empty meaning is said out loud rather than left as a gap: the
        // corpus is still being filled in, and a blank space under a
        // heading reads as a bug in the app.
        Text(
          meaning.isNotEmpty ? meaning : l10n.gitaMeaningSoon,
          style: dev.bodyLarge?.copyWith(
            height: 1.7,
            color: meaning.isNotEmpty
                ? scheme.onSurface
                : scheme.onSurfaceVariant,
            fontStyle: meaning.isNotEmpty ? null : FontStyle.italic,
          ),
        ),

        if (explanation.isNotEmpty) ...[
          const SizedBox(height: 22),
          _SectionLabel(l10n.gitaSectionExplain),
          const SizedBox(height: 6),
          Text(
            explanation,
            style: dev.bodyMedium?.copyWith(
              height: 1.75,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text.toUpperCase(),
      style: theme.textTheme.labelSmall?.copyWith(
        letterSpacing: 1.1,
        fontWeight: FontWeight.w700,
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
