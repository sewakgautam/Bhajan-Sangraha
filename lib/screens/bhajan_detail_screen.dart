import 'dart:async';
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/bhajan.dart';
import '../models/devotional_text.dart';
import '../models/shlok.dart';
import '../services/bhajan_features.dart';
import '../services/review_prompt.dart';
import '../services/usage_tracker.dart';
import '../services/auth_service.dart';
import '../services/bookmark_service.dart';
import '../services/prefs_service.dart';
import '../services/sign_in_flow.dart';
import '../services/share_service.dart';
import '../theme/app_theme.dart';
import '../widgets/attribution_block.dart';
import '../widgets/banner_ad_widget.dart';
import '../widgets/circle_icon_button.dart';
import '../widgets/font_controls.dart';
import '../widgets/suggestion_sheet.dart';
import '../services/app_navigator.dart';
import '../services/now_playing_service.dart';
import '../widgets/now_playing_panel.dart';
import '../widgets/youtube_player_section.dart';

/// Which kind of text this screen was opened on.
///
/// The screen reads a [DevotionalText] and does not otherwise care, but two
/// things outside it do: what gets counted, and what a suggestion filed from
/// here is filed against. A shlok open counted as a bhajan open is how the
/// two numbers meant nothing while these shared a collection.
enum TextKind {
  bhajan(
    openFeature: BhajanFeatures.bhajanOpen,
    suggestFeature: BhajanFeatures.bhajanSuggest,
    feedbackTopic: 'bhajan',
  ),
  shlok(
    openFeature: BhajanFeatures.shlokDetailOpen,
    suggestFeature: BhajanFeatures.bhajanSuggest,
    feedbackTopic: 'shlok',
  );

  const TextKind({
    required this.openFeature,
    required this.suggestFeature,
    required this.feedbackTopic,
  });

  final String openFeature;
  final String suggestFeature;
  final String feedbackTopic;
}

class BhajanDetailScreen extends StatefulWidget {
  const BhajanDetailScreen({
    super.key,
    required this.bhajans,
    this.initialIndex = 0,
    this.kind = TextKind.bhajan,
  });

  /// The list this text was opened from (home, a category filter,
  /// bookmarks, search results, ...) — swiping left/right moves within it.
  ///
  /// Typed as [DevotionalText] rather than `Bhajan` so the same reader
  /// serves the `shloks` collection: a bhajan and a shlok are different
  /// entities but the page that shows one is the same page. The name stays
  /// `bhajans` because every existing caller passes bhajans.
  final List<DevotionalText> bhajans;
  final int initialIndex;

  /// Defaults to [TextKind.bhajan], so no existing caller changes.
  final TextKind kind;

  @override
  State<BhajanDetailScreen> createState() => _BhajanDetailScreenState();
}

class _BhajanDetailScreenState extends State<BhajanDetailScreen> {
  // Font size and view mode are read via ValueListenableBuilder, scoped
  // tightly around just the controls and the lyrics text, rather than
  // through setState on the whole screen. A whole-screen setState rebuilds
  // the PageView page underneath it too, and rebuilding a page that hosts a
  // live YouTube WebView stops its playback — this is what broke the video
  // when switching Devanagari/Roman/both, since that used to go through
  // setState here.
  late final ValueNotifier<double> _fontSizeNotifier;
  late final ValueNotifier<ViewMode> _viewModeNotifier;
  late final PageController _pageController;
  late int _currentIndex;

  /// Counts the bhajan on screen as read once it has been there for
  /// [UsageTracker.readAfter]. Restarted on every page change and cancelled
  /// on the way out, so swiping through a list to reach one bhajan counts
  /// the one that was stopped at — not the six that went past. See the note
  /// on aggregate-only counting in UsageTracker.
  Timer? _readTimer;

  @override
  void initState() {
    super.initState();
    UsageTracker.track(widget.kind.openFeature);
    ReviewPrompt.noteBhajanOpened();
    _fontSizeNotifier = ValueNotifier(PrefsService.instance.getFontSize());
    _viewModeNotifier = ValueNotifier(PrefsService.instance.getViewMode());
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
    NowPlayingService.instance.addOpenHandler(_showPlayingBhajan);
    _armRead();
  }

  void _armRead() {
    _readTimer?.cancel();
    final id = widget.bhajans[_currentIndex].id;
    _readTimer = Timer(UsageTracker.readAfter, () {
      UsageTracker.trackBhajanRead(id);
    });
  }

  @override
  void dispose() {
    _readTimer?.cancel();
    NowPlayingService.instance.removeOpenHandler(_showPlayingBhajan);
    _fontSizeNotifier.dispose();
    _viewModeNotifier.dispose();
    _pageController.dispose();
    super.dispose();
  }

  /// Starts the player on the bhajan at [index], handing it every bhajan
  /// in this list that has a video so it can run on to the next one.
  void _playFrom(int index) {
    final queue = <NowPlayingTrack>[];
    final queued = <String>{};
    final tapped = bhajanVideoId(widget.bhajans[index].youtubeUrl);
    var start = -1;
    for (var i = 0; i < widget.bhajans.length; i++) {
      final bhajan = widget.bhajans[i];
      final videoId = bhajanVideoId(bhajan.youtubeUrl);
      if (videoId == null) continue;
      // Several bhajans can share a video; play it once in a row, and
      // always from the page the reader tapped.
      if (i != index && (videoId == tapped || !queued.add(videoId))) continue;
      if (i == index) start = queue.length;
      queue.add(
        NowPlayingTrack(
          videoId: videoId,
          title: bhajan.titleDevanagari,
          // Opens this bhajan again once this screen is gone. Pushed
          // through the app's navigator because the player's bar lives
          // above it and has no route of its own to push from.
          open: () => appNavigatorKey.currentState?.push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  BhajanDetailScreen(
                    bhajans: widget.bhajans,
                    initialIndex: i,
                    kind: _kindOf(bhajan),
                  ),
            ),
          ),
        ),
      );
    }
    if (start < 0) return;
    NowPlayingService.instance.play(queue: queue, index: start);
  }

  /// Tapping the player's bar while this screen is the one on top moves it
  /// to the bhajan playing, rather than stacking a second copy of the
  /// screen on top of itself.
  bool _showPlayingBhajan(String videoId) {
    if (!mounted) return false;
    final route = ModalRoute.of(context);
    if (route == null || !route.isCurrent) return false;
    // Another bhajan may share this video: stay if this page is playing it.
    if (bhajanVideoId(widget.bhajans[_currentIndex].youtubeUrl) == videoId) {
      return true;
    }
    final index = widget.bhajans.indexWhere(
      (bhajan) => bhajanVideoId(bhajan.youtubeUrl) == videoId,
    );
    if (index < 0) return false;
    if (index != _currentIndex) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
    return true;
  }

  /// Which collection [text] is from. Asked of the page on screen rather than
  /// taken from the widget: search results and bookmarks mix the two, and a
  /// suggestion about a shlok was being filed as one about a bhajan after a
  /// swipe.
  static TextKind _kindOf(DevotionalText text) =>
      text is Shlok ? TextKind.shlok : TextKind.bhajan;

  void _setFontSize(double size) {
    _fontSizeNotifier.value = size;
    PrefsService.instance.setFontSize(
      size,
      uid: AuthService.instance.accountUid,
    );
  }

  void _setViewMode(ViewMode mode) {
    _viewModeNotifier.value = mode;
    PrefsService.instance.setViewMode(mode);
  }

  /// Bookmarking requires sign-in. Returns the signed-in uid, signing the
  /// user in first if needed; null if they cancelled or sign-in failed.
  Future<String?> _ensureSignedInUid() async {
    // accountUid, not currentUser: the anonymous identity the mandali
    // feature creates is not an account anyone can sign back into.
    final existing = AuthService.instance.accountUid;
    if (existing != null) return existing;

    final user = await signInAndReport(context);
    if (user == null) return null;
    if (mounted) {
      _fontSizeNotifier.value = PrefsService.instance.getFontSize();
    }
    return user.uid;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final bhajan = widget.bhajans[_currentIndex];
    final devanagariTextTheme = AppTheme.devanagariTextTheme(
      Theme.of(context).textTheme,
    );
    final signedInUid = AuthService.instance.accountUid;

    final isBookmarked =
        signedInUid != null &&
        BookmarkService.instance.isBookmarked(bhajan.id, uid: signedInUid);

    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 56,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: CircleIconButton(
            icon: Icons.chevron_left,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '#${bhajan.number}',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
            Text(
              bhajan.titleDevanagari,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: devanagariTextTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
            ),
          ],
        ),
        // Same warm glow + gold hairline treatment as the home app bar.
        flexibleSpace: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(-0.7, -1.6),
              radius: 1.6,
              colors: [
                colorScheme.primary.withValues(alpha: 0.12),
                Colors.transparent,
              ],
            ),
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: colorScheme.tertiary.withValues(alpha: 0.35),
          ),
        ),
        actions: [
          CircleIconButton(
            icon: isBookmarked ? Icons.bookmark : Icons.bookmark_border,
            accent: isBookmarked,
            tooltip: isBookmarked ? l10n.bookmarkRemove : l10n.bookmarkAdd,
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final uid = await _ensureSignedInUid();
              if (uid == null) return;
              final nowBookmarked = await BookmarkService.instance.toggle(
                bhajan.id,
                uid: uid,
              );
              if (!mounted) return;
              setState(() {});
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    nowBookmarked ? l10n.bookmarkAdded : l10n.bookmarkRemoved,
                  ),
                  duration: const Duration(seconds: 2),
                ),
              );
              // Saving a bhajan is the clearest "I like this" the app ever
              // gets. Only on add — being asked to rate after REMOVING
              // something would be tone-deaf.
              if (nowBookmarked) {
                UsageTracker.track(BhajanFeatures.bookmarkAdd);
                unawaited(ReviewPrompt.maybeAsk());
              }
            },
          ),
          const SizedBox(width: 8),
          CircleIconButton(
            icon: Icons.share,
            tooltip: l10n.shareTooltip,
            onPressed: () => ShareService.share(bhajan),
          ),
          const SizedBox(width: 8),
          // An app-bar action rather than the floating button the puja
          // vidhi uses. This screen is for reading: a FAB would sit on top
          // of the lyrics, and the page swipes between bhajans, so a
          // button anchored to the screen would drift away from the text
          // it was about. `bhajan` here is the page actually showing.
          CircleIconButton(
            icon: Icons.edit_note,
            tooltip: l10n.suggestSheetTitle,
            onPressed: () {
              UsageTracker.track(BhajanFeatures.bhajanSuggest);
              showSuggestionSheet(
                context,
                topic: _kindOf(bhajan).feedbackTopic,
                subject: bhajan.id,
                // The number and title as the reader sees them — a report
                // filed against "bhajan-212" alone is hard to place when
                // you read it a week later.
                subjectLabel: '${bhajan.number}. ${bhajan.titleDevanagari}',
              );
            },
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ValueListenableBuilder<ViewMode>(
                    valueListenable: _viewModeNotifier,
                    builder: (context, viewMode, _) => _ViewModeDropdown(
                      value: viewMode,
                      onChanged: _setViewMode,
                    ),
                  ),
                  ValueListenableBuilder<double>(
                    valueListenable: _fontSizeNotifier,
                    builder: (context, fontSize, _) => FontControls(
                      fontSize: fontSize,
                      onChanged: _setFontSize,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              height: 1,
              color: Theme.of(
                context,
              ).colorScheme.tertiary.withValues(alpha: 0.3),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: widget.bhajans.length,
                onPageChanged: (index) {
                  setState(() => _currentIndex = index);
                  _armRead();
                },
                itemBuilder: (context, index) {
                  return _BhajanPage(
                    key: ValueKey(widget.bhajans[index].id),
                    bhajan: widget.bhajans[index],
                    // The video is drawn on the page being looked at; the
                    // pages either side of it keep their thumbnails.
                    isActivePage: index == _currentIndex,
                    onPlay: () => _playFrom(index),
                    devanagariTextTheme: devanagariTextTheme,
                    viewModeNotifier: _viewModeNotifier,
                    fontSizeNotifier: _fontSizeNotifier,
                  );
                },
              ),
            ),
            // The source credit is NOT here any more. Pinned, it cost every
            // bhajan about 70dp of permanent height — two lines and a rule
            // held on screen for the whole read, directly above the banner,
            // so the lyrics were squeezed into what was left between the
            // header and a two-block footer. It now scrolls with the text
            // and arrives after the last line, which is also where a credit
            // belongs: you read who wrote it once you have read it.
            //
            // Keeps the collapsed player above this screen's banner rather
            // than over the lyrics, and reserves its space.
            const NowPlayingDock(),
            const BannerAdWidget(),
          ],
        ),
      ),
    );
  }
}

/// A thin gold hairline with a centered diamond mark — the manuscript-style
/// separator used between the video and the lyrics, and between the
/// Devanagari and Roman blocks in "both" view mode.
Widget _buildOrnament(BuildContext context) {
  final tertiary = Theme.of(context).colorScheme.tertiary;
  final line = Container(height: 1, color: tertiary.withValues(alpha: 0.3));
  return Row(
    children: [
      Expanded(child: line),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Text('◆', style: TextStyle(fontSize: 11, color: tertiary)),
      ),
      Expanded(child: line),
    ],
  );
}

Widget _buildLyrics(
  BuildContext context,
  DevotionalText bhajan,
  TextTheme devanagariTextTheme,
  ViewMode viewMode,
  double fontSize,
) {
  final colorScheme = Theme.of(context).colorScheme;
  final devanagariStyle = devanagariTextTheme.bodyLarge?.copyWith(
    fontSize: fontSize,
    height: 1.85,
  );
  final romanStyle = Theme.of(context).textTheme.bodyLarge?.copyWith(
    fontSize: fontSize * 0.85,
    height: 1.75,
    color: colorScheme.onSurfaceVariant,
  );
  final meaningStyle = devanagariTextTheme.bodyMedium?.copyWith(
    fontSize: fontSize * 0.85,
    height: 1.6,
    color: colorScheme.onSurface.withValues(alpha: 0.85),
  );

  final meaning = bhajan.meaningDevanagari;
  final meaningSection = (meaning == null || meaning.isEmpty)
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: colorScheme.secondaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: colorScheme.secondary.withValues(alpha: 0.12),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.menu_book_outlined,
                      size: 14,
                      color: colorScheme.secondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'अर्थ',
                      style: devanagariTextTheme.titleSmall?.copyWith(
                        color: colorScheme.secondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(meaning, style: meaningStyle),
              ],
            ),
          ),
        );

  final Widget lyricsText;
  switch (viewMode) {
    case ViewMode.devanagari:
      lyricsText = Text(bhajan.bodyDevanagari, style: devanagariStyle);
    case ViewMode.roman:
      lyricsText = Text(bhajan.bodyRoman, style: romanStyle);
    case ViewMode.both:
      lyricsText = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(bhajan.bodyDevanagari, style: devanagariStyle),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: _buildOrnament(context),
          ),
          Text(bhajan.bodyRoman, style: romanStyle),
        ],
      );
  }

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        child: lyricsText,
      ),
      meaningSection,
    ],
  );
}

/// One bhajan's scrollable content: video (if any), lyrics, and the
/// meaning block. Owns its own [ScrollController] so it can hide the video
/// the instant the user scrolls away from the very top of the page, and
/// bring it back only once scrolled back to the top.
///
/// This exists because of a real-device bug: a YouTube video is a native
/// WebView layer, and relying on Flutter's own clipping (the
/// [SingleChildScrollView]'s default clip, or even an explicit [ClipRect]
/// around the whole page) wasn't reliably enough to stop it from rendering
/// on top of the fixed header above once scrolled partway past it — on at
/// least one device it still bled through. Forcing
/// `displayWithHybridComposition: true` (the "correct" fix per Flutter's
/// own docs) also isn't an option: it fixed the overlap but broke video
/// rendering entirely on that same device (GPU buffer allocation failures).
///
/// So instead of asking the engine to clip the video correctly, this simply
/// never gives it anything to clip: the video is only ever painted while
/// the page is scrolled to the top, via [Visibility] with `maintainSize`
/// (so the layout doesn't jump) but not `maintainInteractivity` (so it
/// isn't tappable while hidden). Nothing rendered means nothing that can
/// overlap, regardless of how any given device composites platform views.
class _BhajanPage extends StatefulWidget {
  const _BhajanPage({
    super.key,
    required this.bhajan,
    required this.isActivePage,
    required this.onPlay,
    required this.devanagariTextTheme,
    required this.viewModeNotifier,
    required this.fontSizeNotifier,
  });

  final DevotionalText bhajan;
  final bool isActivePage;
  final VoidCallback onPlay;
  final TextTheme devanagariTextTheme;
  final ValueNotifier<ViewMode> viewModeNotifier;
  final ValueNotifier<double> fontSizeNotifier;

  @override
  State<_BhajanPage> createState() => _BhajanPageState();
}

class _BhajanPageState extends State<_BhajanPage> {
  @override
  Widget build(BuildContext context) {
    final videoId = bhajanVideoId(widget.bhajan.youtubeUrl);

    return AnimatedBuilder(
      animation: NowPlayingService.instance,
      builder: (context, _) {
        // The shared player draws itself in this page's card while this is
        // the bhajan playing and the page being looked at. The card then
        // sits above the lyrics instead of scrolling with them: the player
        // is drawn by following this card, and a card that scrolled would
        // carry the video out over the header with it.
        final isLive =
            videoId != null &&
            widget.isActivePage &&
            NowPlayingService.instance.isCurrent(videoId);

        return Column(
          children: [
            if (isLive)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: BhajanVideoCard(
                  videoId: videoId,
                  isLive: true,
                  onPlay: widget.onPlay,
                ),
              ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (videoId != null) ...[
                      if (!isLive) ...[
                        BhajanVideoCard(
                          videoId: videoId,
                          isLive: false,
                          onPlay: widget.onPlay,
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (widget.bhajan case final Bhajan bhajan
                          when bhajan.isVideoRelated) ...[
                        Text(
                          AppLocalizations.of(context)!.relatedVideo,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 16),
                      ],
                      _buildOrnament(context),
                      const SizedBox(height: 16),
                    ],
                    ValueListenableBuilder<ViewMode>(
                      valueListenable: widget.viewModeNotifier,
                      builder: (context, viewMode, _) =>
                          ValueListenableBuilder<double>(
                            valueListenable: widget.fontSizeNotifier,
                            builder: (context, fontSize, _) => _buildLyrics(
                              context,
                              widget.bhajan,
                              widget.devanagariTextTheme,
                              viewMode,
                              fontSize,
                            ),
                          ),
                    ),
                    // After the last line, not pinned under it. Draws
                    // nothing at all when the bhajan has no source fields,
                    // which the pinned version could not do without the
                    // footer changing height from one bhajan to the next.
                    AttributionBlock(bhajan: widget.bhajan),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Compact pill that opens a menu to switch between Devanagari, Roman, and
/// both — replaces the old full-width [SegmentedButton] row so it can sit
/// beside [FontControls] in one header row instead of its own, leaving more
/// vertical room for the lyrics below.
class _ViewModeDropdown extends StatelessWidget {
  const _ViewModeDropdown({required this.value, required this.onChanged});

  final ViewMode value;
  final ValueChanged<ViewMode> onChanged;

  String _label(AppLocalizations l10n, ViewMode mode) => switch (mode) {
    ViewMode.devanagari => l10n.viewModeDevanagari,
    ViewMode.roman => l10n.viewModeRoman,
    ViewMode.both => l10n.viewModeBoth,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;

    return PopupMenuButton<ViewMode>(
      initialValue: value,
      onSelected: onChanged,
      offset: const Offset(0, 46),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      itemBuilder: (context) => ViewMode.values
          .map(
            (mode) =>
                PopupMenuItem(value: mode, child: Text(_label(l10n, mode))),
          )
          .toList(),
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _label(l10n, value),
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.expand_more, size: 18, color: colorScheme.primary),
          ],
        ),
      ),
    );
  }
}
