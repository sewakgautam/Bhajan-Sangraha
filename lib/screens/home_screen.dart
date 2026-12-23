import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../models/bhajan.dart';
import '../models/festival.dart';
import '../models/gita_quote.dart';
import '../models/mandali.dart';
import '../services/bhajan_features.dart';
import '../services/festival_service.dart';
import '../services/hive_service.dart';
import '../services/mandali_cache.dart';
import '../services/my_mandalis.dart';
import '../services/usage_tracker.dart';
import '../utils/app_dates.dart';
import '../widgets/action_feedback.dart';
import '../widgets/banner_ad_widget.dart';
import '../widgets/beta_badge.dart';
import '../widgets/festival_banner.dart';
import '../widgets/mandala_backdrop.dart';
import 'bhajan_detail_screen.dart';
import 'bhajan_list_screen.dart';
import 'coming_soon_screen.dart';
import 'gita_quotes_screen.dart';
import 'shlok_list_screen.dart';
import 'gita_verse_screen.dart';
import 'mandali_home_screen.dart';
import 'mantra_list_screen.dart';
import 'mandali_screen.dart';
import 'puja_list_screen.dart';

/// One module on the grid.
///
/// [open] is null for a module that is not built yet. Those still appear,
/// subdued and badged, rather than hidden: three tiles in a two-column grid
/// reads as a broken page, and a tap on one is counted — it is the only
/// signal we get about which planned module people actually want.
class _Module {
  const _Module({
    required this.icon,
    required this.label,
    required this.tint,
    this.open,
    this.feature,
    this.blurb,
  });

  final IconData icon;
  final String Function(AppLocalizations) label;

  /// Which of the three brand colours this tile wears. Six identical beige
  /// squares are a wall; a tile you can find by colour is a menu.
  final _Tint tint;
  final WidgetBuilder? open;
  final String? feature;

  /// What an unbuilt module will do, for its Coming Soon page. Null for one
  /// that is already here.
  final String Function(AppLocalizations)? blurb;

  bool get isReady => open != null;
}

enum _Tint { saffron, maroon, gold }

final _modules = <_Module>[
  _Module(
    icon: Icons.menu_book_rounded,
    label: (l) => l.homeTileBhajans,
    tint: _Tint.saffron,
    open: (_) => const BhajanListScreen(),
    feature: BhajanFeatures.homeTileBhajans,
  ),
  _Module(
    icon: Icons.local_fire_department_rounded,
    label: (l) => l.homeTilePuja,
    tint: _Tint.maroon,
    open: (_) => const PujaListScreen(),
    feature: BhajanFeatures.pujaOpen,
  ),
  _Module(
    icon: Icons.self_improvement_rounded,
    label: (l) => l.homeTileMantra,
    // Gold, which puts it beside the maroon पूजा rather than beside the
    // gold गीता: the grid is THREE across, so this tile ends the first
    // row and गीता opens the second. Nothing adjacent shares its tint.
    tint: _Tint.gold,
    open: (_) => const MantraListScreen(),
    feature: BhajanFeatures.mantraOpen,
  ),
  // श्लोक, between मन्त्र and गीता: the three recited-text modules sit
  // together, and this is where somebody looking for a stotra will expect
  // to find one now that they are no longer inside the bhajan library.
  _Module(
    icon: Icons.auto_stories_rounded,
    label: (l) => l.homeTileShlok,
    tint: _Tint.maroon,
    open: (_) => const ShlokListScreen(),
    feature: BhajanFeatures.shlokOpen,
  ),
  _Module(
    icon: Icons.menu_book_outlined,
    label: (l) => l.homeTileGita,
    tint: _Tint.gold,
    open: (_) => const GitaQuotesScreen(),
    feature: BhajanFeatures.homeTileGita,
  ),
  _Module(
    icon: Icons.groups_rounded,
    label: (l) => l.homeTileMandali,
    tint: _Tint.saffron,
    open: (_) => const MandaliHomeScreen(),
    feature: BhajanFeatures.homeTileMandali,
  ),
  _Module(
    icon: Icons.music_note_rounded,
    label: (l) => l.homeTileMusic,
    tint: _Tint.gold,
    blurb: (l) => l.musicSoonBlurb,
  ),
  _Module(
    icon: Icons.shopping_bag_rounded,
    label: (l) => l.homeTileStore,
    tint: _Tint.maroon,
    blurb: (l) => l.storeSoonBlurb,
  ),
];

/// The landing screen.
///
/// Something to read first, then everything else. This used to be the bhajan
/// list, which meant the app opened inside one module with no sign the
/// others existed; it is now a page you can arrive at in the morning, read
/// one shlok and one bhajan from, see when the next kirtan is, and leave.
///
/// Everything "today" is picked by [AppDates.dayStamp], not at random: a
/// random pick changes on every rebuild, so scrolling would deal a new
/// verse. This way the choice holds all day and turns over at midnight,
/// which is the only behaviour that makes "आजको" mean anything.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  GitaQuote? _quote;
  Bhajan? _bhajan;
  ({Mandali mandali, MandaliSession session})? _nextKirtan;

  /// How many times this screen has been pulled down since it was opened.
  ///
  /// Added to the day stamp, so a refresh moves today's verse and today's
  /// bhajan on to the next pair instead of redrawing the same two. The day
  /// stamp still decides where the sequence starts, so "आजको" holds for
  /// anyone who simply opens the app — but somebody who has read today's
  /// verse and wants another is no longer told no.
  ///
  /// Deliberately not persisted: it resets when the app is restarted, which
  /// brings back the verse of the day rather than leaving a reader stranded
  /// forty pulls into the corpus.
  int _rotation = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Read once, not per build. `getGitaQuotes` casts the whole list out of
  /// Hive on every call, and the next-kirtan scan walks every cached
  /// session of every mandali this device belongs to.
  void _load() {
    final stamp = AppDates.dayStamp() + _rotation;

    // Prefer a verse that has its Nepali meaning.
    //
    // The corpus is the whole Gita now, and only a few dozen of its verses
    // have been given a Nepali meaning so far. Picking uniformly would
    // mean the home card shows bare Sanskrit on most days — which, on the
    // one card most people read, is the module at its worst rather than
    // its best. The full text stays reachable through Gita Gyan; this
    // chooses what to lead with.
    //
    // Falls back to the whole list, so a corpus with no meanings at all
    // still shows a verse rather than an empty space.
    final quotes = HiveService.instance.getGitaQuotes();
    final explained = quotes
        .where((q) => (q.meaningDevanagari ?? '').trim().isNotEmpty)
        .toList();
    final versePool = explained.isEmpty ? quotes : explained;
    _quote = versePool.isEmpty ? null : versePool[stamp % versePool.length];

    // No filtering needed any more. This used to exclude
    // `category == 'shlok'` before picking, because the 345 imported
    // Sanskrit texts shared this collection and the first run of this
    // screen offered किराताष्टकम् — a stotra — under "आजको भजन". They are
    // their own collection now, so everything here is something sung.
    // HiveService.purgeMigratedShloksIfNeeded() is what guarantees that on
    // a phone that cached them under the old arrangement.
    final pool = HiveService.instance.bhajansByNumber();
    // A different offset from the verse, so the two are not locked into
    // moving together every day.
    _bhajan = pool.isEmpty ? null : pool[(stamp * 7 + 3) % pool.length];

    _nextKirtan = _findNextKirtan();
  }

  /// The soonest upcoming kirtan across every mandali on this device.
  ///
  /// Cache only — the home screen must draw on its first frame and this is
  /// a glance, not the mandali screen. A stale answer is corrected the
  /// moment they open the group.
  ({Mandali mandali, MandaliSession session})? _findNextKirtan() {
    final now = DateTime.now();
    ({Mandali mandali, MandaliSession session})? best;
    for (final id in MyMandalis.instance.ids) {
      final mandali = MandaliCache.instance.mandali(id);
      if (mandali == null || mandali.isSuspended) continue;
      for (final s in MandaliCache.instance.sessions(id) ?? const []) {
        final at = s.scheduledAt;
        if (at == null || at.isBefore(now)) continue;
        if (s.effectiveStatus() == SessionStatus.done) continue;
        if (best == null || at.isBefore(best.session.scheduledAt!)) {
          best = (mandali: mandali, session: s);
        }
      }
    }
    return best;
  }

  /// Pull to refresh: fetch, then move on to the next verse and bhajan.
  ///
  /// The sync is what the gesture nominally does, but on a corpus that
  /// changes weekly it almost never visibly changes anything — so a pull
  /// looked broken. Advancing the picks makes the gesture mean "give me
  /// something else", which is what people were reaching for.
  Future<void> _refresh() async {
    await refreshCorpus(context);
    if (!mounted) return;
    setState(() {
      _rotation++;
      _load();
    });
  }

  String _greeting(AppLocalizations l10n) => switch (AppDates.partOfDay()) {
    0 => l10n.greetingMorning,
    1 => l10n.greetingAfternoon,
    2 => l10n.greetingEvening,
    _ => l10n.greetingNight,
  };

  String _festivalName(BuildContext context, Festival f) =>
      Localizations.localeOf(context).languageCode == 'ne'
      ? f.nameDevanagari
      : f.nameEnglish;

  void _openModule(_Module m) {
    final l10n = AppLocalizations.of(context)!;
    final builder = m.open;
    if (builder == null) {
      UsageTracker.track(BhajanFeatures.homeTileSoon);
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ComingSoonScreen(
            title: m.label(l10n),
            icon: m.icon,
            blurb: m.blurb?.call(l10n) ?? l10n.comingSoonBody,
            accent: _accentOf(context, m.tint),
          ),
        ),
      );
      return;
    }
    if (m.feature != null) UsageTracker.track(m.feature!);
    _pushAndReload(builder);
  }

  /// Opens today's verse in full.
  ///
  /// The whole chapter is handed over, not the single verse, so the reader
  /// can carry on through it by swiping — arriving at one verse of the Gita
  /// and being able to go no further is a dead end.
  /// Opens a screen, and looks again at today's cards on the way back. The
  /// next kirtan was only worked out when Home was first built, so adding or
  /// cancelling one left the old answer up.
  Future<void> _pushAndReload(WidgetBuilder builder) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: builder));
    if (mounted) setState(_load);
  }

  void _openTodayGyan() {
    final q = _quote;
    if (q == null) return;
    UsageTracker.track(BhajanFeatures.gitaVerseOpen);

    final groups = groupGitaByChapter(HiveService.instance.getGitaQuotes());
    final group = groups.firstWhere(
      (g) => g.quotes.any((x) => x.id == q.id),
      orElse: () => GitaChapterGroup(chapter: q.chapter, quotes: [q]),
    );
    final index = group.quotes.indexWhere((x) => x.id == q.id);

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GitaVerseScreen(
          quotes: group.quotes,
          initialIndex: index < 0 ? 0 : index,
        ),
      ),
    );
  }

  void _openTodayBhajan() {
    final b = _bhajan;
    if (b == null) return;
    UsageTracker.track(BhajanFeatures.homeTileBhajans);
    // The whole corpus, positioned on today's bhajan — not `[b]`.
    //
    // The player's queue is built from whatever list the detail screen was
    // opened with (BhajanDetailScreen._playFrom), so a one-item list meant
    // a one-item queue: `hasNext` was false, and the Next button on the
    // player bar sat greyed out for good. This tile is the most-used way
    // into a bhajan, so that was most of the app. It also means swiping
    // from here now walks the corpus, the way it does from every other
    // entry point.
    final pool = HiveService.instance.bhajansByNumber();
    final index = pool.indexWhere((x) => x.id == b.id);
    Navigator.of(context).push(
      MaterialPageRoute(
        // indexWhere can still miss if the cache changed under us between
        // the pick and the tap; one bhajan with no Next beats no bhajan.
        builder: (_) => index < 0
            ? BhajanDetailScreen(bhajans: [b], initialIndex: 0)
            : BhajanDetailScreen(bhajans: pool, initialIndex: index),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    final festivals = FestivalService.instance.activeFestivals();
    final festival = festivals.firstOrNull;

    // There is no AppBar here, so nothing sets the status bar icons. Without
    // this they keep whatever the previous screen left behind — white icons
    // on the cream surface, i.e. invisible.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Light icons in both themes. The strip behind the status bar is the
      // band's own top colour now — maroon in light mode, a dark wash in
      // dark mode — so dark icons would be unreadable on either.
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        body: RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // Pinned, with a zero-height toolbar.
              //
              // The band has to run behind the status bar, or the clock sits
              // on bare page colour and reads as a seam across the top. But
              // a plain scrolling header that bleeds up there let section
              // headings slide under the clock and collide with it.
              //
              // Pinning solves both: the band scrolls away as before, and
              // what remains is a strip of its own top colour — so the
              // status bar matches the card at rest AND after scrolling,
              // and nothing ever passes beneath it.
              SliverAppBar(
                pinned: true,
                toolbarHeight: 0,
                automaticallyImplyLeading: false,
                expandedHeight: _bandHeight(context),
                backgroundColor: _bandTop(context),
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                // The same rounded bottom the header itself has.
                //
                // Without it the Material behind the header paints a square
                // rect of flat maroon, and the header's rounded corners cut
                // away to reveal it — two dark wedges at the bottom corners
                // of the card. Both layers have to be the same shape.
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(_bandRadius),
                  ),
                ),
                flexibleSpace: FlexibleSpaceBar(
                  // Scrolls with the list rather than parallaxing: the band
                  // has rounded bottom corners, and sliding them at half
                  // speed past the content below looks like a mistake.
                  collapseMode: CollapseMode.none,
                  background: _Header(
                    greeting: _greeting(l10n),
                    date: AppDates.dateWithWeekday(DateTime.now(), locale),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
                sliver: SliverList.list(
                  children: [
                    if (festival != null) ...[
                      FestivalBanner(
                        festival: festival,
                        festivalName: {
                          for (final f in festivals) _festivalName(context, f),
                        }.join(', '),
                        categoryLabel: '',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const BhajanListScreen(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],

                    // The next kirtan sits above everything the app can show
                    // every day, because it is the only thing here with a
                    // deadline. It appears solely when there is one.
                    if (_nextKirtan != null) ...[
                      _KirtanStrip(
                        label: l10n.homeNextKirtan,
                        mandali: _nextKirtan!.mandali,
                        session: _nextKirtan!.session,
                        onTap: () {
                          final id = _nextKirtan!.mandali.id;
                          _pushAndReload((_) => MandaliScreen(mandaliId: id));
                        },
                      ),
                      const SizedBox(height: 18),
                    ],

                    if (_quote != null) ...[
                      _SectionHeader(
                        title: l10n.homeTodayGyan,
                        actionLabel: l10n.homeSeeAll,
                        onAction: () {
                          UsageTracker.track(BhajanFeatures.homeTileGita);
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const GitaQuotesScreen(),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      _ShlokCard(quote: _quote!, onTap: _openTodayGyan),
                      const SizedBox(height: 22),
                    ],

                    if (_bhajan != null) ...[
                      _SectionHeader(
                        title: l10n.homeTodayBhajan,
                        actionLabel: l10n.homeSeeAll,
                        onAction: () {
                          UsageTracker.track(BhajanFeatures.homeTileBhajans);
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const BhajanListScreen(),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      _BhajanCard(bhajan: _bhajan!, onTap: _openTodayBhajan),
                      const SizedBox(height: 22),
                    ],

                    _SectionHeader(title: l10n.homeModules),
                    const SizedBox(height: 10),
                    Builder(
                      builder: (context) {
                        final scale =
                            MediaQuery.textScalerOf(context).scale(16) / 16;
                        return GridView.count(
                          // Three across, at every width. A third of a
                          // phone is roughly 110dp, so _ModuleCard sizes
                          // its icon and label down to suit.
                          crossAxisCount: 3,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          // Explicitly zero, and it has to stay that way.
                          //
                          // A BoxScrollView with a null padding quietly
                          // adopts the ambient MediaQuery's VERTICAL
                          // padding, so this grid was inheriting the status
                          // bar inset as ~45dp of space above its first row
                          // and the gesture inset below its last. That was
                          // the gap under "सबै सेवा", and the dead space
                          // beneath the cards.
                          padding: EdgeInsets.zero,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          // Taller than wide: the narrower column wraps
                          // the longer Devanagari labels onto two lines,
                          // and the icon, both lines and the "छिट्टै"
                          // badge all have to fit above and below them.
                          childAspectRatio: scale > 1.3 ? 0.66 : 0.82,
                          children: [
                            for (final m in _modules)
                              _ModuleCard(
                                module: m,
                                onTap: () => _openModule(m),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              // Last on the page, below the module grid.
              //
              // Home had no banner at all for a while, because the pinned one
              // above the nav bar cost ~100dp on the one screen whose whole
              // job is six cards and today's reading. Down here it costs
              // nothing until somebody scrolls past everything else, and the
              // people who see it are the ones who stayed rather than the
              // ones passing through in two seconds.
              //
              // Its own sliver, outside the list's 16dp side padding: the
              // banner is sized to the full device width and would overflow
              // by 32dp inside it.
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(bottom: 20),
                  child: Center(child: BannerAdWidget()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Which brand colour a tint resolves to. Shared by the home tile and the
/// Coming Soon page it opens, so arriving there reads as having opened that
/// tile rather than having gone somewhere unrelated.
Color _accentOf(BuildContext context, _Tint tint) {
  final scheme = Theme.of(context).colorScheme;
  return switch (tint) {
    _Tint.saffron => scheme.primary,
    _Tint.maroon => scheme.secondary,
    _Tint.gold => scheme.tertiary,
  };
}

/// The band's bottom corner radius. Shared by the header and by the
/// SliverAppBar behind it — if the two ever differ, the mismatch shows as
/// coloured wedges in the corners.
const double _bandRadius = 28;

/// The band's top colour: what sits behind the status bar once the header
/// has scrolled away. Shared with [_Header] so the two cannot drift apart.
Color _bandTop(BuildContext context) {
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  return theme.brightness == Brightness.dark
      ? Color.alphaBlend(
          scheme.secondary.withValues(alpha: 0.30),
          scheme.surface,
        )
      : scheme.secondary;
}

/// How tall the band is, excluding the status-bar inset the sliver adds.
///
/// Measured from the text theme rather than hard-coded: Devanagari sets
/// taller than Latin at the same size, and the greeting has to survive the
/// largest font setting without the sliver's extent clipping it. Biased
/// high on purpose — overshooting adds a few pixels of gradient,
/// undershooting cuts the date line in half.
double _bandHeight(BuildContext context) {
  final tt = Theme.of(context).textTheme;
  final ts = MediaQuery.textScalerOf(context);
  final greeting = ts.scale(tt.headlineSmall?.fontSize ?? 24) * 1.55;
  final date = ts.scale(tt.bodyMedium?.fontSize ?? 14) * 1.6;
  return 20 + greeting + 4 + date + 26;
}

/// The warm band at the top: greeting and date.
class _Header extends StatelessWidget {
  const _Header({required this.greeting, required this.date});

  final String greeting;
  final String date;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    // Deeper than the page, so the content below reads as sitting on it.
    // In dark mode the same gradient at full strength is a glare, so it is
    // pulled right back.
    final a = _bandTop(context);
    final b = isDark ? scheme.primary.withValues(alpha: 0.26) : scheme.primary;
    final onBand = isDark ? scheme.onSurface : Colors.white;
    final top = MediaQuery.paddingOf(context).top;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          // Straight down, not corner to corner. The top edge is then one
          // flat colour, which is exactly what lets the pinned strip behind
          // the status bar match the card.
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [a, b],
        ),
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(_bandRadius),
        ),
      ),
      // The padding sits INSIDE the Stack, not on the Container.
      //
      // A Stack takes its size from its non-positioned child, so with the
      // padding on the Container the Stack was only as tall as the two
      // lines of text — and Positioned.fill handed the backdrop about
      // 18dp to draw a mandala in. It rendered as a dot. With the padding
      // as the Stack's child, the Stack spans the whole band and the
      // backdrop gets the height it needs.
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(_bandRadius),
              ),
              child: MandalaBackdrop(
                color: onBand.withValues(alpha: isDark ? 0.27 : 0.30),
                // Larger than the band is tall, so the ring runs off the
                // top and bottom edges. At 0.9 it sat entirely inside the
                // band and read as a small logo parked in the corner;
                // overflowing it reads as pattern behind the greeting,
                // which is what a backdrop is for.
                heightFraction: 2.00, //changing the size of the mandala
                rightInset: -85, // shifting the mandala to the right
                // Centre the ring on the visible part of the band. The
                // backdrop spans the status bar too, and centring across
                // all of it would push the mandala down off the greeting.
                topInset: top,
              ),
            ),
          ),
          Padding(
            // The sliver stretches this behind the status bar, so the inset
            // is added back here to keep the greeting clear of the clock.
            padding: EdgeInsets.fromLTRB(20, top + 20, 20, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  greeting,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: onBand,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  date,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: onBand.withValues(alpha: 0.86),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.actionLabel, this.onAction});

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: Text(actionLabel!),
          ),
      ],
    );
  }
}

/// Today's verse. Sanskrit first, the Nepali meaning under it.
///
/// Wears the Gita Gyan module's own identity — the same gold tint and the
/// same open-book icon as its tile in the grid below — because it is a way
/// into that module, and a card that looks unrelated to the tile it leads
/// to makes the home screen read as a pile of unconnected widgets.
///
/// Tapping it opens the verse in full. It used to do nothing, which made
/// the most inviting thing on the page the one dead end on it.
class _ShlokCard extends StatelessWidget {
  const _ShlokCard({required this.quote, required this.onTap});

  final GitaQuote quote;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final meaning = quote.meaningDevanagari?.trim() ?? '';
    final hasMeaning = meaning.isNotEmpty;

    // The Material is transparent: the gradient below is the card's own
    // surface, and a colour here would sit on top of it. It is here only
    // so the ink splash is clipped to the rounded rect.
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // The module's name and icon, so the card and the tile it
              // opens are recognisably the same thing.
              Row(
                children: [
                  Icon(
                    Icons.auto_stories_rounded,
                    size: 17,
                    color: scheme.tertiary,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    l10n.homeTileGita,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.tertiary,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                  // Badged here too. This card is the most-read surface in
                  // the app and the verse on it is the same machine-read
                  // text as the module's; saying beta only behind a tap
                  // would be saying it where fewest people look.
                  const SizedBox(width: 8),
                  const BetaBadge(),
                  const Spacer(),
                  if ((quote.chapterVerse ?? '').isNotEmpty)
                    Text(
                      quote.chapterVerse!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),

              // Nepali first and in the heavier face; the Sanskrit under
              // it, quieter.
              //
              // The other way round for a while, on the reasoning that
              // the verse is the thing and the meaning is the gloss. But
              // almost nobody reading this app reads Sanskrit — they
              // recognise it, which is not the same — so leading with it
              // put the part that can actually be understood in the
              // position the eye treats as a footnote. Whoever wants the
              // verse itself is one tap from it, with transliteration.
              //
              // When there is no meaning the Sanskrit is promoted back:
              // the alternative is a card led by a subtitle with nothing
              // above it.
              if (hasMeaning)
                Text(
                  meaning,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    height: 1.55,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              if (hasMeaning) const SizedBox(height: 9),
              Text(
                quote.textDevanagari.trim(),
                maxLines: hasMeaning ? 2 : null,
                overflow: hasMeaning ? TextOverflow.ellipsis : null,
                style:
                    (hasMeaning
                            ? theme.textTheme.bodyMedium
                            : theme.textTheme.titleMedium)
                        ?.copyWith(
                          height: 1.6,
                          fontWeight: hasMeaning
                              ? FontWeight.w500
                              : FontWeight.w600,
                          color: hasMeaning
                              ? scheme.onSurfaceVariant
                              : scheme.onSurface,
                        ),
              ),
              const SizedBox(height: 10),
              // Says the tap exists. Without it a card with no chevron and
              // no button is indistinguishable from the decoration it was.
              Row(
                children: [
                  Text(
                    l10n.gitaReadFull,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.tertiary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: scheme.tertiary,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Today's bhajan: title, the opening line, and where to find it.
class _BhajanCard extends StatelessWidget {
  const _BhajanCard({required this.bhajan, required this.onTap});

  final Bhajan bhajan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final opening = bhajan.firstLineDevanagari.trim().isNotEmpty
        ? bhajan.firstLineDevanagari.trim()
        : bhajan.lyricsDevanagari.split('\n').first.trim();

    return Material(
      color: scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: scheme.primaryContainer,
                ),
                child: Icon(
                  Icons.play_arrow_rounded,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bhajan.titleDevanagari,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      opening,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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

/// The soonest kirtan: when, and whose house.
class _KirtanStrip extends StatelessWidget {
  const _KirtanStrip({
    required this.label,
    required this.mandali,
    required this.session,
    required this.onTap,
  });

  final String label;
  final Mandali mandali;
  final MandaliSession session;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locale = Localizations.localeOf(context);
    final at = session.scheduledAt!;

    return Material(
      color: scheme.secondaryContainer,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(
                session.isMandir
                    ? Icons.temple_hindu_rounded
                    : Icons.home_rounded,
                color: scheme.onSecondaryContainer,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label.toUpperCase(),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSecondaryContainer.withValues(
                          alpha: 0.8,
                        ),
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      session.venueLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: scheme.onSecondaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${AppDates.dateAndTime(at, locale)} · ${mandali.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSecondaryContainer.withValues(
                          alpha: 0.9,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModuleCard extends StatelessWidget {
  const _ModuleCard({required this.module, required this.onTap});

  final _Module module;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ready = module.isReady;

    final accent = _accentOf(context, module.tint);

    return Material(
      color: scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: ready
                  ? accent.withValues(alpha: 0.30)
                  : scheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ready
                      ? accent.withValues(alpha: 0.16)
                      : scheme.surfaceContainerHighest,
                ),
                child: Icon(
                  module.icon,
                  size: 22,
                  color: ready
                      ? accent
                      : scheme.onSurfaceVariant.withValues(alpha: 0.65),
                ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: Text(
                  module.label(l10n),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  // One size down from titleSmall: at a third of the width
                  // "संगीत सिकौँ" and "मेरो मण्डली" have to wrap, and the
                  // larger face pushed the second line out of the card.
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                    color: ready
                        ? scheme.onSurface
                        : scheme.onSurfaceVariant.withValues(alpha: 0.75),
                  ),
                ),
              ),
              if (!ready) ...[
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    l10n.homeSoonBadge,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
