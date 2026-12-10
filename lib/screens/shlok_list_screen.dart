import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/shlok.dart';
import '../services/bhajan_features.dart';
import '../services/hive_service.dart';
import '../services/sync_service.dart';
import '../services/usage_tracker.dart';
import '../theme/app_theme.dart';
import '../utils/app_dates.dart';
import '../widgets/branded_app_bar_title.dart';
import 'bhajan_detail_screen.dart';

/// The Devanagari name of each deity the shlok corpus is classified under.
///
/// The corpus stores `deity` as a lowercase roman key (see `DEITY` in
/// tools/import/build.py) because it is matched in code. A group header has
/// to show a name, and a देवता's name is Devanagari in both locales — the
/// same reasoning as `deity_devanagari` on a mantra, except that there are
/// ten keys here rather than one per document, so the label belongs in the
/// app instead of being repeated across 345 documents.
///
/// An unknown key falls through to itself rather than to a placeholder: a
/// deity added to the classifier without being added here shows up under
/// its raw key, which looks wrong and therefore gets fixed. Dropping it
/// would hide the texts entirely.
String shlokDeityLabel(String key) => switch (key) {
  'ganesh' => 'गणेश',
  'shiv' => 'शिव',
  'bishnu' => 'विष्णु',
  'devi' => 'देवी',
  'krishna' => 'कृष्ण',
  'ram' => 'राम',
  'hanuman' => 'हनुमान',
  'lakshmi' => 'लक्ष्मी',
  'surya' => 'सूर्य',
  'other' => 'अन्य',
  _ => key,
};

/// Note the key spellings: the shlok corpus classifies to `shiv` and
/// `bishnu` where the mantra corpus uses `shiva` and `vishnu`. They are two
/// independently built datasets and the keys are matched against their own
/// data, so they are mapped separately here rather than normalised into one
/// another — rewriting either set of keys would mean rewriting documents to
/// fix a cosmetic mismatch nobody can see.
IconData shlokDeityIcon(String key) => switch (key) {
  'ganesh' => Icons.auto_awesome_rounded,
  'shiv' => Icons.change_history_rounded,
  'bishnu' => Icons.brightness_7_rounded,
  'devi' => Icons.spa_rounded,
  'hanuman' => Icons.bolt_rounded,
  'surya' => Icons.wb_sunny_rounded,
  'lakshmi' => Icons.filter_vintage_rounded,
  'krishna' => Icons.music_note_rounded,
  'ram' => Icons.brightness_low_rounded,
  _ => Icons.auto_stories_rounded,
};

/// श्लोक सङ्ग्रह — the imported Sanskrit shlok and stotra.
///
/// ## Why this is not the bhajan library
///
/// All 345 of these used to BE bhajans: documents in the `bhajans`
/// collection whose `category` was the constant `'shlok'`. Nothing about
/// that was free. The home screen had to filter them out before it could
/// pick "today's bhajan", or it would offer a Sanskrit stotra as something
/// to sing. The website needed a lookup table so a category page would not
/// be headed "Shlok Bhajans", a phrase nobody searches for. The admin
/// listed 345 stotra interleaved with 78 Nepali bhajans, so finding a
/// bhajan to proofread meant paging past stotra. And every open of one
/// counted as `bhajan_open`, which made that number mean nothing.
///
/// They are a different kind of text: not sung, no tune, a different
/// language, and reached by looking for a deity rather than by browsing
/// titles in number order. So this screen groups by देवता, the way the
/// mantra screen does, rather than listing by number the way the bhajan
/// library does.
///
/// The reader itself is shared — see [BhajanDetailScreen], which takes a
/// [DevotionalText]. Being separate entities does not mean two copies of
/// one page.
class ShlokListScreen extends StatefulWidget {
  const ShlokListScreen({super.key});

  @override
  State<ShlokListScreen> createState() => _ShlokListScreenState();
}

class _ShlokListScreenState extends State<ShlokListScreen> {
  @override
  void initState() {
    super.initState();
    UsageTracker.track(BhajanFeatures.shlokOpen);
  }

  Future<void> _refresh() async {
    await SyncService.instance.forceRefresh();
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context);
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);
    final shloks = HiveService.instance.shloksByDeity();

    return Scaffold(
      appBar: AppBar(
        title: BrandedAppBarTitle(
          title: l10n.shlokScreenTitle,
          style: dev.headlineSmall,
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: shloks.isEmpty
            ? ListView(
                children: [
                  const SizedBox(height: 100),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      l10n.shlokNoShloksYet,
                      textAlign: TextAlign.center,
                      style: dev.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              )
            : _ShlokList(shloks: shloks, locale: locale),
      ),
    );
  }
}

/// One row of the flattened list: either a deity header or a shlok.
sealed class _Row {
  const _Row();
}

class _HeaderRow extends _Row {
  const _HeaderRow({required this.deity, required this.count, required this.first});
  final String deity;
  final int count;
  final bool first;
}

class _ShlokRow extends _Row {
  const _ShlokRow(this.shlok, this.indexInCorpus);
  final Shlok shlok;

  /// Where this shlok sits in the whole sorted corpus, so opening it hands
  /// the reader the full list to swipe through rather than one deity's.
  final int indexInCorpus;
}

class _ShlokList extends StatelessWidget {
  const _ShlokList({required this.shloks, required this.locale});

  final List<Shlok> shloks;
  final Locale locale;

  /// Flattens the grouped corpus into one row list.
  ///
  /// `ListView.builder` over this rather than the mantra screen's eager
  /// `ListView(children: rows)`: twelve mantras can all be built up front,
  /// 345 shloks plus ten headers cannot. Built once per build rather than
  /// per row, and cheap — the sort it depends on is already cached by
  /// [HiveService.shloksByDeity].
  List<_Row> _rows() {
    final counts = <String, int>{};
    for (final s in shloks) {
      counts[s.deity] = (counts[s.deity] ?? 0) + 1;
    }

    final rows = <_Row>[];
    String? deity;
    for (var i = 0; i < shloks.length; i++) {
      final s = shloks[i];
      if (s.deity != deity) {
        deity = s.deity;
        rows.add(
          _HeaderRow(
            deity: s.deity,
            count: counts[s.deity] ?? 0,
            // No rule above the first group — it would read as a divider
            // under the subtitle rather than as a heading.
            first: rows.isEmpty,
          ),
        );
      }
      rows.add(_ShlokRow(s, i));
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);
    final rows = _rows();

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 28),
      // +1 for the subtitle, which scrolls away with the list rather than
      // holding a line of the screen for the whole of a 345-row scroll.
      itemCount: rows.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
            child: Text(
              l10n.shlokListSubtitle,
              style: dev.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          );
        }
        final row = rows[index - 1];
        return switch (row) {
          _HeaderRow() => _DeityHeader(
            icon: shlokDeityIcon(row.deity),
            label: shlokDeityLabel(row.deity),
            count: l10n.shlokCountLabel(AppDates.number(row.count, locale)),
            first: row.first,
          ),
          _ShlokRow() => Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 9),
            child: _ShlokCard(
              shlok: row.shlok,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => BhajanDetailScreen(
                    bhajans: shloks,
                    initialIndex: row.indexInCorpus,
                    kind: TextKind.shlok,
                  ),
                ),
              ),
            ),
          ),
        };
      },
    );
  }
}

class _DeityHeader extends StatelessWidget {
  const _DeityHeader({
    required this.icon,
    required this.label,
    required this.count,
    required this.first,
  });

  final IconData icon;
  final String label;
  final String count;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);

    return Padding(
      padding: EdgeInsets.fromLTRB(16, first ? 14 : 20, 16, 10),
      child: Row(
        children: [
          Icon(icon, size: 18, color: scheme.secondary),
          const SizedBox(width: 9),
          Text(
            label,
            style: dev.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: scheme.secondary,
            ),
          ),
          const SizedBox(width: 9),
          Text(
            count,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Divider(
              color: scheme.outlineVariant.withValues(alpha: 0.6),
              height: 1,
            ),
          ),
        ],
      ),
    );
  }
}

/// One shlok: its title, and the first line under it.
///
/// The first line rather than the genre, because the first line is how
/// somebody recognises a text they half-remember — which is the whole
/// reason they are scrolling a list of 345 of them.
class _ShlokCard extends StatelessWidget {
  const _ShlokCard({required this.shlok, required this.onTap});

  final Shlok shlok;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shlok.titleDevanagari,
                      style: dev.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (shlok.firstLineDevanagari.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        shlok.firstLineDevanagari,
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
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
