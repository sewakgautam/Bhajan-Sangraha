import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../models/mantra.dart';
import '../services/app_navigator.dart';
import '../services/auth_service.dart';
import '../services/bhajan_features.dart';
import '../services/hive_service.dart';
import '../services/now_playing_service.dart';
import '../services/prefs_service.dart';
import '../services/share_service.dart';
import '../services/usage_tracker.dart';
import '../theme/app_theme.dart';
import '../utils/app_dates.dart';
import '../widgets/beta_badge.dart';
import '../widgets/font_controls.dart';
import '../widgets/youtube_player_section.dart';
import 'mantra_list_screen.dart' show MantraPronunciationNote, mantraDeityIcon;

/// One mantra, in full.
///
/// ## The text is the page
///
/// Unlike a bhajan, which is read top to bottom while it is sung, a mantra
/// is read once and then repeated from memory — often with the eyes shut,
/// often 108 times. So the Devanagari sits at the top at its own size,
/// above everything else, with the transliteration directly beneath it:
/// those two lines are what somebody opened this page for, and the meaning
/// and the practice notes are what they read the first time and never
/// again.
///
/// The font stepper is shared with the bhajan detail screen rather than
/// kept local, so a reader who has already set their size once does not
/// have to set it again here. It is wired to the same `font_size` pref and
/// the same account sync.
///
/// ## Why there is no bookmark button
///
/// Bookmarks are keyed to bhajan ids — `uid:bhajanId` in Hive, and
/// `users/{uid}/bookmarks` in Firestore, resolved through
/// `HiveService.bhajansById()`. A mantra is not a bhajan and has no id in
/// that space, so bookmarking one would mean widening the bookmark model
/// to carry a type alongside the id, and migrating every stored bookmark.
/// That is worth doing, and it is not this change. Twelve mantras in seven
/// groups are findable by scrolling; four hundred would not be.
///
/// ## The recitation
///
/// Reading a mantra is not the same as knowing how to say it, and the
/// transliteration can only carry so much — `Om Tryambakam Yajamahe` tells
/// you the syllables and nothing about where the line breathes. So a
/// mantra with a `youtube_url` gets the same card, and the same single
/// shared player, as a bhajan: [BhajanVideoCard] over
/// [NowPlayingService], mounted above the navigator, so going back to the
/// list does not cut the recitation off halfway through. Some people open
/// this page only to listen.
///
/// The queue handed to the player is every mantra that has a video, in
/// corpus order, read from Hive rather than passed in — this screen is
/// pushed with one mantra and the list it came from is not a parameter, and
/// a player that stops dead after one mantra is worse than one that reads
/// the collection itself.
class MantraDetailScreen extends StatefulWidget {
  const MantraDetailScreen({super.key, required this.mantra});

  final Mantra mantra;

  @override
  State<MantraDetailScreen> createState() => _MantraDetailScreenState();
}

class _MantraDetailScreenState extends State<MantraDetailScreen> {
  late double _fontSize;

  @override
  void initState() {
    super.initState();
    _fontSize = PrefsService.instance.getFontSize();
    NowPlayingService.instance.addOpenHandler(_isAlreadyShowing);
  }

  @override
  void dispose() {
    NowPlayingService.instance.removeOpenHandler(_isAlreadyShowing);
    super.dispose();
  }

  /// Tapping the player's bar while the mantra playing is the one already
  /// on screen does nothing, instead of pushing a second copy of this
  /// screen on top of itself. Any other mantra falls through to the
  /// queue's own `open`.
  bool _isAlreadyShowing(String videoId) {
    if (!mounted) return false;
    return bhajanVideoId(widget.mantra.youtubeUrl) == videoId;
  }

  /// Starts the player on this mantra, handing it every other mantra that
  /// has a video so it can run on through the collection.
  void _play() {
    UsageTracker.track(BhajanFeatures.mantraVideoPlay);
    final mantras = HiveService.instance.getMantras();
    final queue = <NowPlayingTrack>[];
    var start = -1;
    for (final mantra in mantras) {
      final videoId = bhajanVideoId(mantra.youtubeUrl);
      if (videoId == null) continue;
      if (mantra.id == widget.mantra.id) start = queue.length;
      queue.add(
        NowPlayingTrack(
          videoId: videoId,
          title: mantra.titleDevanagari,
          // Pushed through the app's navigator, not this route's: the
          // player's bar lives above the navigator and outlives this
          // screen, so by the time it needs to open a mantra this
          // context may be gone.
          open: () => appNavigatorKey.currentState?.push(
            MaterialPageRoute<void>(
              builder: (_) => MantraDetailScreen(mantra: mantra),
            ),
          ),
        ),
      );
    }
    // The mantra tapped is not in Hive's copy of the corpus — it was
    // opened from a stale route after a sync, say. Play it on its own
    // rather than nothing at all.
    if (start < 0) {
      final videoId = bhajanVideoId(widget.mantra.youtubeUrl);
      if (videoId == null) return;
      queue
        ..clear()
        ..add(
          NowPlayingTrack(
            videoId: videoId,
            title: widget.mantra.titleDevanagari,
            open: () {},
          ),
        );
      start = 0;
    }
    NowPlayingService.instance.play(queue: queue, index: start);
  }

  void _setFontSize(double size) {
    setState(() => _fontSize = size);
    PrefsService.instance.setFontSize(
      size,
      uid: AuthService.instance.accountUid,
    );
  }

  void _copy(String title, String text) {
    final l10n = AppLocalizations.of(context)!;
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.mantraCopied(title)),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locale = Localizations.localeOf(context);
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);
    final m = widget.mantra;
    final videoId = bhajanVideoId(m.youtubeUrl);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(mantraDeityIcon(m.deity), size: 20, color: scheme.secondary),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                m.titleDevanagari,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: dev.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: l10n.shareTooltip,
            onPressed: () => ShareService.shareMantra(m),
          ),
          const Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: BetaBadge()),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: NowPlayingService.instance,
        builder: (context, _) {
          // The shared player draws itself in this page's card while this
          // mantra is the one playing. The card then pins above the scroll
          // view instead of sitting in it: the player follows the card's
          // position on screen, and a card that scrolled would carry the
          // video up over the app bar with it.
          final isLive =
              videoId != null && NowPlayingService.instance.isCurrent(videoId);

          return Column(
            children: [
              if (isLive)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                  child: BhajanVideoCard(
                    videoId: videoId,
                    isLive: true,
                    onPlay: _play,
                  ),
                ),
              Expanded(
                child: _body(
                  context,
                  l10n: l10n,
                  theme: theme,
                  scheme: scheme,
                  locale: locale,
                  dev: dev,
                  // Null while the player is up there: the text keeps the
                  // top of the scroll view, and the card is not drawn twice.
                  videoId: isLive ? null : videoId,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _body(
    BuildContext context, {
    required AppLocalizations l10n,
    required ThemeData theme,
    required ColorScheme scheme,
    required Locale locale,
    required TextTheme dev,
    required String? videoId,
  }) {
    final m = widget.mantra;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
      children: [
        // The mantra itself, first and largest.
        _TextCard(
          mantra: m,
          fontSize: _fontSize,
          onCopy: () => _copy(m.titleDevanagari, m.textDevanagari),
        ),
        const SizedBox(height: 12),

        // Below the text, not above it: the Devanagari is what the page
        // is for, and somebody who came only to listen has a thumbnail
        // in the first screenful either way.
        if (videoId != null) ...[
          BhajanVideoCard(videoId: videoId, isLive: false, onPlay: _play),
          const SizedBox(height: 12),
        ],

        Row(
          children: [
            Text(
              l10n.fontSize,
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const Spacer(),
            FontControls(fontSize: _fontSize, onChanged: _setFontSize),
          ],
        ),
        const SizedBox(height: 14),

        if (m.meaningDevanagari.isNotEmpty) ...[
          _Card(
            icon: Icons.translate_rounded,
            title: l10n.mantraSectionMeaning,
            accent: scheme.primary,
            child: Text(
              m.meaningDevanagari,
              style: dev.bodyMedium?.copyWith(height: 1.75),
            ),
          ),
          const SizedBox(height: 12),
        ],

        if (m.hasPractice) ...[
          _Card(
            icon: Icons.repeat_rounded,
            title: l10n.mantraSectionPractice,
            accent: scheme.secondary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (m.hasJapCount)
                  _Fact(
                    label: l10n.mantraJapLabel,
                    value: l10n.mantraJapCount(
                      AppDates.number(m.japCount, locale),
                    ),
                  ),
                if (m.bestTime.isNotEmpty)
                  _Fact(label: l10n.mantraBestTimeLabel, value: m.bestTime),
                if (m.benefit.isNotEmpty)
                  _Fact(
                    label: l10n.mantraBenefitLabel,
                    value: m.benefit,
                    last: true,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        const MantraPronunciationNote(),
      ],
    );
  }
}

/// The mantra text and its transliteration.
///
/// One card holding both, not two: they are the same thing said twice, and
/// a card edge between them would suggest the roman line is a separate
/// piece of content to be read in its own right rather than a reading aid
/// for the line above it.
class _TextCard extends StatelessWidget {
  const _TextCard({
    required this.mantra,
    required this.fontSize,
    required this.onCopy,
  });

  final Mantra mantra;
  final double fontSize;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 15, 10, 17),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.tertiary.withValues(alpha: 0.16),
            scheme.primary.withValues(alpha: 0.06),
          ],
        ),
        border: Border.all(color: scheme.tertiary.withValues(alpha: 0.38)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: SelectableText(
                  mantra.textDevanagari,
                  style: dev.bodyLarge?.copyWith(
                    fontSize: fontSize + 3,
                    height: 1.95,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.copy_rounded, size: 18),
                visualDensity: VisualDensity.compact,
                color: scheme.onSurfaceVariant,
                onPressed: onCopy,
                tooltip: l10n.copyTooltip,
              ),
            ],
          ),
          if (mantra.textRoman.isNotEmpty) ...[
            const SizedBox(height: 12),
            Divider(
              height: 1,
              thickness: 1,
              color: scheme.tertiary.withValues(alpha: 0.26),
            ),
            const SizedBox(height: 11),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.mantraRomanLabel,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    mantra.textRoman,
                    // Not scaled with the stepper. The stepper is there for
                    // the Devanagari, which is what gets read at arm's
                    // length; letting the roman grow with it pushes the
                    // mantra itself off the first screen.
                    style: theme.textTheme.bodyMedium?.copyWith(
                      height: 1.7,
                      color: scheme.onSurfaceVariant,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A plain section card.
///
/// Headings are marked by size, weight, an icon and a card edge rather
/// than by small-caps labels — `toUpperCase()` does nothing to Devanagari,
/// so a letterspaced grey label above a Devanagari paragraph reads as one
/// undifferentiated block. Same reasoning as the puja detail screen.
class _Card extends StatelessWidget {
  const _Card({
    required this.icon,
    required this.title,
    required this.accent,
    required this.child,
  });

  final IconData icon;
  final String title;
  final Color accent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 15),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: scheme.surfaceContainerLow,
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  color: accent.withValues(alpha: 0.15),
                ),
                child: Icon(icon, size: 17, color: accent),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  title,
                  style: dev.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 12),
            child: Divider(
              height: 1,
              thickness: 1,
              color: accent.withValues(alpha: 0.18),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// A labelled fact inside the practice card.
class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value, this.last = false});

  final String label;
  final String value;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);

    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: dev.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(value, style: dev.bodyMedium?.copyWith(height: 1.7)),
        ],
      ),
    );
  }
}
