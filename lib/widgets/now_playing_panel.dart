import 'package:flutter/material.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../l10n/app_localizations.dart';
import '../services/now_playing_service.dart';
import '../services/pocket_lock.dart';

/// Height of the collapsed bar.
const double nowPlayingBarHeight = 64;

/// Width of the video in the collapsed bar. 16:9 of this is 63dp, so the
/// video fits the bar's height.
const double _miniVideoWidth = 112;
const double _miniVideoHeight = _miniVideoWidth * 9 / 16;

/// Wraps the whole app so the shared player outlives every route.
///
/// Pass as `MaterialApp.builder`'s result: whatever `builder` returns sits
/// *above* the app's navigator, so a widget placed here is untouched when a
/// route is pushed or popped and a tab changes. Three things it has to get
/// right:
///
///  * **Its own [Overlay].** On mobile the player hosts its WebView in an
///    `OverlayPortal`, and that needs an [Overlay] above it — there is none
///    above `MaterialApp.builder`, since the only one the app otherwise has
///    belongs to the navigator *below* here. Putting the navigator inside
///    this one as well is what lets the player's fullscreen cover the app.
///  * **A tree shape that never changes.** Nothing is ever inserted above
///    the navigator, which would rebuild it from scratch and throw the
///    whole route stack away; and the player keeps one unchanging path
///    through [_PlayerLayer] whether it is drawn in a card or in the bar,
///    since a new element there means a new WebView and a video that
///    reloads from the beginning.
///  * **Staying out of the way.** Only [_PlayerLayer] listens to the
///    service, so the app below is not rebuilt every time the player
///    reports a tick.
class NowPlayingHost extends StatefulWidget {
  const NowPlayingHost({super.key, required this.child});

  /// The app's navigator, as given to `MaterialApp.builder`.
  final Widget child;

  @override
  State<NowPlayingHost> createState() => _NowPlayingHostState();
}

class _NowPlayingHostState extends State<NowPlayingHost> {
  late final OverlayEntry _entry = OverlayEntry(builder: _buildContents);

  @override
  void didUpdateWidget(NowPlayingHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    // An OverlayEntry's builder closure is captured once, so a rebuild with
    // a new navigator widget (a theme or locale change rebuilds MaterialApp)
    // would otherwise keep showing the stale one.
    if (widget.child != oldWidget.child) _entry.markNeedsBuild();
  }

  Widget _buildContents(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        // The anchor of last resort, for a screen that reserves no strip of
        // its own: the bar rests on the bottom of the screen there rather
        // than following something that is no longer on screen.
        Positioned(
          left: 0,
          right: 0,
          bottom: MediaQuery.paddingOf(context).bottom,
          height: nowPlayingBarHeight,
          child: _AnchorTarget(
            anchor: NowPlayingService.instance.fallbackAnchor,
          ),
        ),
        const Positioned(left: 0, top: 0, child: _PlayerLayer()),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Overlay(initialEntries: [_entry]);
  }
}

/// Offers a place for the shared player to be drawn, and tells the service
/// where it is by way of a [LayerLink] — never by measured coordinates,
/// which a route transition or a scroll invalidates the moment they are
/// taken.
///
/// Sized by its parent: give it tight constraints.
class _Anchor extends StatefulWidget {
  const _Anchor({required this.isSlot});

  final bool isSlot;

  @override
  State<_Anchor> createState() => _AnchorState();
}

class _AnchorState extends State<_Anchor> {
  late final NowPlayingAnchor _anchor = NowPlayingAnchor(isSlot: widget.isSlot);

  @override
  void initState() {
    super.initState();
    NowPlayingService.instance.registerAnchor(_anchor);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) {
      NowPlayingService.instance.updateAnchor(_anchor, route: route);
    }
  }

  @override
  void dispose() {
    NowPlayingService.instance.unregisterAnchor(_anchor);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _AnchorTarget(anchor: _anchor);
}

/// The anchor's actual target: reports the size it was given and marks the
/// spot for the player to follow.
class _AnchorTarget extends StatelessWidget {
  const _AnchorTarget({required this.anchor});

  final NowPlayingAnchor anchor;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        if (size.isFinite && !size.isEmpty && size != anchor.size) {
          NowPlayingService.instance.updateAnchor(anchor, size: size);
        }
        return CompositedTransformTarget(
          link: anchor.link,
          child: const SizedBox.expand(),
        );
      },
    );
  }
}

/// The strip the collapsed bar draws in: place it immediately above a
/// screen's own bottom chrome — the banner ad and the navigation bar — so
/// the bar sits on top of them instead of over the screen's content.
///
/// It reserves the bar's height as real layout space, so the bar never
/// covers anything, and is zero-height whenever the bar is not showing. A
/// screen with no dock is not broken: the bar simply rests on the bottom of
/// the screen there.
class NowPlayingDock extends StatelessWidget {
  const NowPlayingDock({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: NowPlayingService.instance,
      builder: (context, _) {
        final isMini = NowPlayingService.instance.mode == NowPlayingMode.mini;
        return SizedBox(
          width: double.infinity,
          height: isMini ? nowPlayingBarHeight : 0,
          // The strip collapses, but the anchor inside it keeps the bar's
          // full height: an anchor that reported a height of zero would
          // leave the player with nowhere to be drawn for a frame, and a
          // player with nowhere to be drawn is a destroyed WebView and a
          // bhajan that stops.
          child: const OverflowBox(
            alignment: Alignment.topLeft,
            minHeight: nowPlayingBarHeight,
            maxHeight: nowPlayingBarHeight,
            child: _Anchor(isSlot: false),
          ),
        );
      },
    );
  }
}

/// The video's place in a bhajan page: put it where that page's thumbnail
/// was, and the player is drawn there instead of in the bar.
///
/// Mount it only on the page the video belongs to, and only while that page
/// is the one being looked at.
class NowPlayingSlot extends StatelessWidget {
  const NowPlayingSlot({super.key});

  @override
  Widget build(BuildContext context) {
    return const AspectRatio(aspectRatio: 16 / 9, child: _Anchor(isSlot: true));
  }
}

/// The player, drawn at whichever anchor is currently active.
///
/// The video's *layout* size never changes — only the scale it is drawn at.
/// The player package sizes its WebView from this placeholder's layout
/// size, and resizing the WebView makes the YouTube iframe reload and
/// report a pause, which is what used to stop a bhajan when the player
/// moved between a card and the bar. Scaling leaves the WebView untouched.
class _PlayerLayer extends StatelessWidget {
  const _PlayerLayer();

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: NowPlayingService.instance,
      builder: (context, _) {
        final service = NowPlayingService.instance;
        final controller = service.controller;
        if (controller == null) return const SizedBox.shrink();

        final anchor = service.activeAnchor;
        final isInline = anchor.isSlot;
        // Never shrink away over a size that has not been reported yet:
        // dropping the player from the tree, even for one frame, destroys
        // its WebView and with it the playback and every control.
        final size = anchor.size.isEmpty
            ? Size(MediaQuery.sizeOf(context).width, nowPlayingBarHeight)
            : anchor.size;
        final colorScheme = Theme.of(context).colorScheme;
        // What the WebView is laid out at, whatever it is drawn at.
        final renderWidth = MediaQuery.sizeOf(context).width;
        final renderHeight = renderWidth * 9 / 16;

        // The follower must stay the outermost widget here. It is painted
        // where its anchor is but laid out at the top-left corner of the
        // screen, and its hit testing knows to undo that. Wrapping it in
        // any ordinary widget puts an untransformed bounds check back on
        // top, which tests taps meant for the bar against a box at the top
        // of the screen -- and every button on the bar goes dead.
        return CompositedTransformFollower(
          link: anchor.link,
          showWhenUnlinked: false,
          child: IgnorePointer(
            // A sheet or dialog is open over the page: let its barrier
            // have the taps that land on the player.
            ignoring: service.isUnderOverlayRoute,
            child: SizedBox(
              width: size.width,
              height: size.height,
              child: Material(
                color: isInline
                    ? Colors.transparent
                    : colorScheme.surfaceContainerHigh,
                elevation: isInline ? 0 : 8,
                child: Row(
                  children: [
                    SizedBox(
                      width: isInline ? size.width : _miniVideoWidth,
                      height: isInline ? size.height : _miniVideoHeight,
                      child: FittedBox(
                        fit: BoxFit.fill,
                        child: SizedBox(
                          width: renderWidth,
                          height: renderHeight,
                          child: YoutubePlayer(
                            controller: controller,
                            keepAlive: true,
                            // Constant, and it has to stay constant. The
                            // package wraps its WebView in a GestureDetector
                            // only when this is true, so a flag that varied
                            // with the anchor would move the WebView in the
                            // element tree every time the player went between
                            // the card and the bar -- Android would detach and
                            // re-attach it, the video element would pause and
                            // fall back to the last buffered keyframe, and the
                            // bhajan would repeat the second you had just
                            // heard. Fullscreen is reached by the player's own
                            // button instead (`showFullscreenButton`), which
                            // is also the only sensible way in from a 112dp
                            // video in the bar.
                            enableFullScreenOnVerticalDrag: false,
                          ),
                        ),
                      ),
                    ),
                    if (!isInline) Expanded(child: _controlsFor(service)),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The bar's title and buttons.
///
/// Every value shown is passed in rather than read from the service inside
/// [build]: a widget built with identical arguments is skipped by Flutter's
/// element update, so a `const` version of this would freeze with the play
/// icon and title it was first built with.
_Controls _controlsFor(NowPlayingService service) {
  return _Controls(
    title: service.title ?? '',
    isPlaying: service.isPlaying,
    hasEnded: service.hasEnded,
    hasNext: service.hasNext,
  );
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.title,
    required this.isPlaying,
    required this.hasEnded,
    required this.hasNext,
  });

  final String title;
  final bool isPlaying;
  final bool hasEnded;
  final bool hasNext;

  @override
  Widget build(BuildContext context) {
    final service = NowPlayingService.instance;
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return SizedBox(
      height: nowPlayingBarHeight,
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              // Tapping the bar opens the bhajan it is playing.
              onTap: service.openPlaying,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: service.togglePlayPause,
            tooltip: isPlaying ? l10n.playerPause : l10n.playerPlay,
            icon: Icon(
              hasEnded
                  ? Icons.replay
                  : isPlaying
                  ? Icons.pause
                  : Icons.play_arrow,
            ),
          ),
          IconButton(
            // Greyed out on the last video with one, rather than hidden,
            // so the buttons do not shuffle about under the user's thumb.
            onPressed: hasNext ? service.next : null,
            tooltip: l10n.playerNext,
            icon: const Icon(Icons.skip_next),
          ),
          IconButton(
            // Carry the phone without it being driven by a pocket. Here
            // rather than in a menu because it is only wanted at the moment
            // something is playing, which is exactly when this bar is up.
            onPressed: PocketLock.instance.lock,
            tooltip: l10n.pocketLockButton,
            icon: const Icon(Icons.lock_outline),
          ),
          IconButton(
            onPressed: service.stop,
            tooltip: l10n.playerClose,
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }
}
