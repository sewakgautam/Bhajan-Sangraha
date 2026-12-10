import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/mantra.dart';
import '../services/bhajan_features.dart';
import '../services/hive_service.dart';
import '../services/sync_service.dart';
import '../services/usage_tracker.dart';
import '../theme/app_theme.dart';
import '../utils/app_dates.dart';
import '../widgets/beta_badge.dart';
import '../widgets/branded_app_bar_title.dart';
import 'mantra_detail_screen.dart';

/// Which icon stands for each deity.
///
/// Keyed off the corpus's `deity` field, like [pujaIcon] is keyed off
/// `icon`, and deliberately sharing three of its choices — गणेश, शिव and
/// विष्णु mean the same thing in both modules, and giving the same deity
/// two different glyphs in one app would be a small lie about how the
/// content is organised.
IconData mantraDeityIcon(String key) => switch (key) {
  'ganesh' => Icons.auto_awesome_rounded,
  'shiva' => Icons.change_history_rounded,
  'vishnu' => Icons.brightness_7_rounded,
  'devi' => Icons.spa_rounded,
  'hanuman' => Icons.bolt_rounded,
  'surya' => Icons.wb_sunny_rounded,
  'gayatri' => Icons.light_mode_rounded,
  _ => Icons.self_improvement_rounded,
};

/// मन्त्र सङ्ग्रह — the nitya mantras, one row each.
///
/// ## Why this is not a page in the bhajan library
///
/// All twelve of these used to be a single bhajan: `bhajan-066`, "नित्य
/// मन्त्र संग्रह", with every mantra pasted end to end into one lyrics
/// field. Somebody who wanted the गायत्री मन्त्र had to find that one
/// entry in a list of 433, open it, and scroll past nine other mantras to
/// reach it. They could not bookmark it, and searching for a line from it
/// landed them at the top of the blob rather than at the line.
///
/// Splitting them into twelve documents is most of the fix. Giving them
/// their own screen is the rest of it: a mantra is not read the way a
/// bhajan is. A bhajan is sung from the top, so the library is a list of
/// titles in number order. A mantra is looked up — "which one is for
/// आरोग्य", "how many times do I say this" — so this list groups by देवता
/// and puts the jap count on the row, where it can be read without opening
/// anything.
class MantraListScreen extends StatefulWidget {
  const MantraListScreen({super.key});

  @override
  State<MantraListScreen> createState() => _MantraListScreenState();
}

class _MantraListScreenState extends State<MantraListScreen> {
  @override
  void initState() {
    super.initState();
    UsageTracker.track(BhajanFeatures.mantraOpen);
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
    final mantras = HiveService.instance.getMantras();

    return Scaffold(
      appBar: AppBar(
        title: BrandedAppBarTitle(
          title: l10n.mantraScreenTitle,
          style: dev.headlineSmall,
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 14),
            child: Center(child: BetaBadge()),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: mantras.isEmpty
            ? ListView(
                children: [
                  const SizedBox(height: 100),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      l10n.mantraNoMantrasYet,
                      textAlign: TextAlign.center,
                      style: dev.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              )
            : _MantraList(mantras: mantras, locale: locale),
      ),
    );
  }
}

/// The grouped list.
///
/// Rows are built from a flattened list of entries rather than a nested
/// `ListView` per deity: nesting would either need a fixed height per
/// group or shrink-wrap each one, and both scroll badly. Flattening keeps
/// one lazily built list for the whole screen.
class _MantraList extends StatelessWidget {
  const _MantraList({required this.mantras, required this.locale});

  final List<Mantra> mantras;
  final Locale locale;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);

    // The corpus guarantees each deity's mantras are contiguous in `order`
    // (validated in tools/import/upload_mantras.py), so a header is needed
    // exactly where the deity changes from the row before.
    final rows = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
        child: Text(
          l10n.mantraListSubtitle,
          style: dev.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
      const Padding(
        padding: EdgeInsets.fromLTRB(12, 10, 12, 2),
        child: MantraPronunciationNote(),
      ),
    ];

    String? deity;
    for (var i = 0; i < mantras.length; i++) {
      final m = mantras[i];
      if (m.deity != deity) {
        deity = m.deity;
        final count = mantras.where((x) => x.deity == deity).length;
        rows.add(
          _DeityHeader(
            icon: mantraDeityIcon(m.deity),
            label: m.deityDevanagari,
            count: l10n.mantraCountLabel(AppDates.number(count, locale)),
            // No rule above the first group — it would read as a divider
            // between the note and the list rather than as a heading.
            first: i == 0,
          ),
        );
      }
      rows.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 9),
          child: _MantraCard(mantra: m, locale: locale),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: rows,
    );
  }
}

/// The note that a mantra depends on being said right.
///
/// Shown on the list and again on every mantra, for the same reason the
/// puja module repeats its tradition note: the two screens are reached
/// independently, and this is the one caveat in the module that is not
/// safe to miss. A transliteration is an aid to somebody who already knows
/// roughly how the words sound — it is not a substitute for being taught.
class MantraPronunciationNote extends StatelessWidget {
  const MantraPronunciationNote({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.record_voice_over_outlined,
            size: 17,
            color: scheme.onSecondaryContainer,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.mantraPronunciationNote,
              style: AppTheme.devanagariTextTheme(theme.textTheme).bodySmall
                  ?.copyWith(color: scheme.onSecondaryContainer, height: 1.55),
            ),
          ),
        ],
      ),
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
              height: 1,
              thickness: 1,
              color: scheme.secondary.withValues(alpha: 0.26),
            ),
          ),
        ],
      ),
    );
  }
}

class _MantraCard extends StatelessWidget {
  const _MantraCard({required this.mantra, required this.locale});

  final Mantra mantra;
  final Locale locale;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);

    // The first line of the mantra itself, not the meaning: it is what
    // somebody scanning for a half-remembered mantra recognises, and for
    // the six one-line mantras here it is the whole text.
    final firstLine = mantra.textDevanagari.split('\n').first.trim();

    return Material(
      color: scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          UsageTracker.track(BhajanFeatures.mantraDetailOpen);
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => MantraDetailScreen(mantra: mantra),
            ),
          );
        },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: scheme.secondary.withValues(alpha: 0.28)),
          ),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mantra.titleDevanagari,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: dev.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (firstLine.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        firstLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: dev.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    // How many times to say it, before they commit to it —
                    // 108 is a different proposition from 3.
                    if (mantra.hasJapCount) ...[
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Icon(
                            Icons.repeat_rounded,
                            size: 13,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            l10n.mantraJapCount(
                              AppDates.number(mantra.japCount, locale),
                            ),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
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
