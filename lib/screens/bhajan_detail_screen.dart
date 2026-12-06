import 'dart:async';
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/bhajan.dart';
import '../services/bhajan_features.dart';
import '../services/review_prompt.dart';
import '../services/usage_tracker.dart';
import '../services/auth_service.dart';
import '../services/bookmark_service.dart';
import '../services/prefs_service.dart';
import '../services/share_service.dart';
import '../theme/app_theme.dart';
import '../widgets/attribution_block.dart';
import '../widgets/banner_ad_widget.dart';
import '../widgets/circle_icon_button.dart';
import '../widgets/font_controls.dart';
import '../widgets/suggestion_sheet.dart';
import '../widgets/youtube_player_section.dart';

class BhajanDetailScreen extends StatefulWidget {
  const BhajanDetailScreen({
    super.key,
    required this.bhajans,
    this.initialIndex = 0,
  });

  /// The list this bhajan was opened from (home, a category filter,
  /// bookmarks, search results, ...) — swiping left/right moves within it.
  final List<Bhajan> bhajans;
  final int initialIndex;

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

  @override
  void initState() {
    super.initState();
    UsageTracker.track(BhajanFeatures.bhajanOpen);
    ReviewPrompt.noteBhajanOpened();
    _fontSizeNotifier = ValueNotifier(PrefsService.instance.getFontSize());
    _viewModeNotifier = ValueNotifier(PrefsService.instance.getViewMode());
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _fontSizeNotifier.dispose();
    _viewModeNotifier.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _setFontSize(double size) {
    _fontSizeNotifier.value = size;
    PrefsService.instance.setFontSize(size, uid: AuthService.instance.accountUid);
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

    try {
      final user = await AuthService.instance.signInWithGoogle();
      if (user == null) return null;
      await BookmarkService.instance.reconcile(user.uid);
      await PrefsService.instance.syncFontSizeOnSignIn(user.uid);
      if (!mounted) return user.uid;
      _fontSizeNotifier.value = PrefsService.instance.getFontSize();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.signedInAndSynced(user.displayName ?? ''),
          ),
        ),
      );
      return user.uid;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.signInFailed)),
        );
      }
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final bhajan = widget.bhajans[_currentIndex];
    final devanagariTextTheme =
        AppTheme.devanagariTextTheme(Theme.of(context).textTheme);
    final signedInUid = AuthService.instance.accountUid;

    final isBookmarked = signedInUid != null &&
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
              colors: [colorScheme.primary.withValues(alpha: 0.12), Colors.transparent],
            ),
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: colorScheme.tertiary.withValues(alpha: 0.35)),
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
              final nowBookmarked =
                  await BookmarkService.instance.toggle(bhajan.id, uid: uid);
              if (!mounted) return;
              setState(() {});
              messenger.showSnackBar(
                SnackBar(
                  content: Text(nowBookmarked ? l10n.bookmarkAdded : l10n.bookmarkRemoved),
                  duration: const Duration(seconds: 2),
                ),
              );
              // Saving a bhajan is the clearest "I like this" the app ever
              // gets. Only on add — being asked to rate after REMOVING
              // something would be tone-deaf.
              if (nowBookmarked) unawaited(ReviewPrompt.maybeAsk());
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
                topic: 'bhajan',
                subject: bhajan.id,
                // The number and title as the reader sees them — a report
                // filed against "bhajan-212" alone is hard to place when
                // you read it a week later.
                subjectLabel:
                    '${bhajan.number}. ${bhajan.titleDevanagari}',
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
                    builder: (context, viewMode, _) =>
                        _ViewModeDropdown(value: viewMode, onChanged: _setViewMode),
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
            Container(height: 1, color: Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.3)),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: widget.bhajans.length,
                onPageChanged: (index) => setState(() => _currentIndex = index),
                itemBuilder: (context, index) {
                  return _BhajanPage(
                    key: ValueKey(widget.bhajans[index].id),
                    bhajan: widget.bhajans[index],
                    devanagariTextTheme: devanagariTextTheme,
                    viewModeNotifier: _viewModeNotifier,
                    fontSizeNotifier: _fontSizeNotifier,
                  );
                },
              ),
            ),
            AttributionBlock(bhajan: bhajan),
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
  Bhajan bhajan,
  TextTheme devanagariTextTheme,
  ViewMode viewMode,
  double fontSize,
) {
  final colorScheme = Theme.of(context).colorScheme;
  final devanagariStyle =
        devanagariTextTheme.bodyLarge?.copyWith(fontSize: fontSize, height: 1.85);
    final romanStyle = Theme.of(context)
        .textTheme
        .bodyLarge
        ?.copyWith(fontSize: fontSize * 0.85, height: 1.75, color: colorScheme.onSurfaceVariant);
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
                border: Border.all(color: colorScheme.secondary.withValues(alpha: 0.12)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.menu_book_outlined, size: 14, color: colorScheme.secondary),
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
        lyricsText = Text(bhajan.lyricsDevanagari, style: devanagariStyle);
      case ViewMode.roman:
        lyricsText = Text(bhajan.lyricsRoman, style: romanStyle);
      case ViewMode.both:
        lyricsText = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(bhajan.lyricsDevanagari, style: devanagariStyle),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: _buildOrnament(context),
            ),
            Text(bhajan.lyricsRoman, style: romanStyle),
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
            border: Border.all(color: colorScheme.outlineVariant.withValues(alpha: 0.5)),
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
    required this.devanagariTextTheme,
    required this.viewModeNotifier,
    required this.fontSizeNotifier,
  });

  final Bhajan bhajan;
  final TextTheme devanagariTextTheme;
  final ValueNotifier<ViewMode> viewModeNotifier;
  final ValueNotifier<double> fontSizeNotifier;

  @override
  State<_BhajanPage> createState() => _BhajanPageState();
}

class _BhajanPageState extends State<_BhajanPage> {
  final _scrollController = ScrollController();
  final _videoKey = GlobalKey();
  double? _videoHeight;
  double _revealFraction = 1;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureVideo());
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _measureVideo() {
    if (_videoHeight != null) return;
    final box = _videoKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize && mounted) {
      setState(() => _videoHeight = box.size.height);
    }
  }

  void _onScroll() {
    final height = _videoHeight;
    if (height == null || height <= 0) return;
    final fraction = (1 - _scrollController.offset / height).clamp(0.0, 1.0);
    if (fraction != _revealFraction) {
      setState(() => _revealFraction = fraction);
    }
  }

  @override
  Widget build(BuildContext context) {
    final youtubeUrl = widget.bhajan.youtubeUrl;
    final hasVideo = youtubeUrl != null && youtubeUrl.isNotEmpty;

    return SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasVideo) ...[
            // Scrolls normally with everything below it, and is clipped
            // from the top as it scrolls past the header — via a tight
            // ClipRect immediately around just this widget (not a distant
            // ancestor around the whole scroll area, which wasn't reliably
            // respected by the video's native WebView layer on at least one
            // real device), with a custom clipper that shrinks in lockstep
            // with scroll offset instead of relying on the Scrollable's own
            // viewport clip.
            //
            // Critically, this SizedBox's own LAYOUT SIZE stays constant
            // (locked in once measured) — only what's *painted* inside it
            // via the clipper changes with scroll. An earlier version used
            // Align(heightFactor: ...) to shrink the box itself, which
            // changes its contribution to the scrollable's total height on
            // every scroll frame — that fights with the scroll position
            // itself (shrinking content above the viewport while a fixed
            // pixel offset is applied to it) and threw the video wildly out
            // of position. Keeping layout size fixed and only clipping
            // paint avoids that feedback loop entirely.
            SizedBox(
              key: _videoKey,
              width: double.infinity,
              child: ClipRect(
                clipper: _revealFraction >= 1
                    ? null
                    : _BottomUpRevealClipper(_revealFraction),
                child: YoutubePlayerSection(youtubeUrl: youtubeUrl),
              ),
            ),
            const SizedBox(height: 16),
            _buildOrnament(context),
            const SizedBox(height: 16),
          ],
          ValueListenableBuilder<ViewMode>(
            valueListenable: widget.viewModeNotifier,
            builder: (context, viewMode, _) => ValueListenableBuilder<double>(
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
        ],
      ),
    );
  }
}

/// Clips to just the bottom `revealFraction` of the given size — used to
/// make the video look like it's scrolling up and disappearing under the
/// header from the top, while its underlying box keeps its full, constant
/// layout size (see the comment where this is used).
class _BottomUpRevealClipper extends CustomClipper<Rect> {
  const _BottomUpRevealClipper(this.revealFraction);

  final double revealFraction;

  @override
  Rect getClip(Size size) {
    final hiddenHeight = size.height * (1 - revealFraction);
    return Rect.fromLTWH(0, hiddenHeight, size.width, size.height - hiddenHeight);
  }

  @override
  bool shouldReclip(covariant _BottomUpRevealClipper oldClipper) =>
      oldClipper.revealFraction != revealFraction;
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
          .map((mode) => PopupMenuItem(value: mode, child: Text(_label(l10n, mode))))
          .toList(),
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colorScheme.outlineVariant.withValues(alpha: 0.5)),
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
