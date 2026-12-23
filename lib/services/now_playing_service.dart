import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import 'pocket_lock.dart';

/// Where the shared player is currently drawn.
enum NowPlayingMode {
  /// Nothing loaded.
  hidden,

  /// In a bhajan page's own video card, where its thumbnail was.
  inline,

  /// In the bar above the current screen's bottom chrome.
  mini,
}

/// A place the shared player can be drawn: a bhajan page's video card
/// ([isSlot]), or the strip a screen reserves above its bottom chrome.
///
/// The player follows the anchor's [link] rather than any measured
/// coordinates. A route transition scales and shifts the routes it animates
/// and a scroll moves the card, so every measured position is stale the
/// frame after it is taken — which is what sent the bar to arbitrary parts
/// of the screen. A [LayerLink] is resolved by the compositor each frame
/// instead, costing nothing per frame and never being wrong.
class NowPlayingAnchor {
  NowPlayingAnchor({required this.isSlot});

  final LayerLink link = LayerLink();

  /// True for a bhajan page's video card, false for a bar strip.
  final bool isSlot;

  /// The route this anchor lives on; null for the app-wide fallback, which
  /// sits above the navigator and so belongs to no route.
  ModalRoute<dynamic>? route;

  /// The anchor's own size, which the player is drawn at.
  Size size = Size.zero;
}

/// One video in what the player is working through: a bhajan with a video,
/// in the order of the list it was started from.
class NowPlayingTrack {
  const NowPlayingTrack({
    required this.videoId,
    required this.title,
    required this.open,
  });

  final String videoId;

  /// Shown in the player's bar.
  final String title;

  /// Opens the bhajan page this video belongs to.
  final VoidCallback open;
}

/// The app's one and only YouTube player.
///
/// The player used to live inside the bhajan detail screen, which meant
/// leaving that screen tore the WebView down and stopped the aarti halfway
/// through. The player now belongs to the app rather than to a route: this
/// holds the single [YoutubePlayerController], and [NowPlayingHost] mounts
/// the one player widget above the navigator so it survives every push, pop
/// and tab change. A screen only ever hands a video id over to [play] and
/// offers an anchor to draw it at — nothing below the navigator owns a
/// player of its own.
///
/// Never disposed: it lives as long as the app does, like the other
/// `*.instance` controllers in this project.
class NowPlayingService extends ChangeNotifier with WidgetsBindingObserver {
  NowPlayingService._();

  static final NowPlayingService instance = NowPlayingService._();

  /// Tracks which page is on top, so the player draws on the screen the
  /// user is actually looking at. Pass to `MaterialApp.navigatorObservers`.
  ///
  /// A single shared instance: a `Navigator` asserts if the same observer is
  /// attached twice, and rebuilding `MaterialApp` must not hand it a new one.
  static final NavigatorObserver routeObserver = _NowPlayingRouteObserver();

  YoutubePlayerController? _controller;
  StreamSubscription<YoutubePlayerValue>? _subscription;
  String? _videoId;
  String? _title;
  bool _isPlaying = false;
  bool _hasEnded = false;
  DateTime? _resizedAt;
  StreamSubscription<YoutubeVideoState>? _positionSubscription;
  Duration _position = Duration.zero;
  Duration? _resumeFrom;

  /// The video a play was asked for while the device had no connection.
  /// No player is created for it: the YouTube iframe cannot load offline
  /// and the WebView would sit there as a blank white box, which reads as
  /// a broken app. The bhajan's own card shows why instead, and offers to
  /// try again.
  String? _offlineVideoId;
  List<NowPlayingTrack> _offlineQueue = const [];
  int _offlineIndex = -1;

  /// Whether [videoId] is the video that could not be played for want of a
  /// connection. Asked by a bhajan's card about its own video, so a card
  /// swiped to afterwards is not left carrying someone else's bad news.
  bool isOfflineFor(String? videoId) =>
      videoId != null && videoId == _offlineVideoId;

  /// The videos in the list this one was started from, and where in them
  /// the player is. What [next] walks along.
  List<NowPlayingTrack> _queue = const [];
  int _index = -1;

  /// Set by a bhajan page so tapping the bar jumps to the playing bhajan
  /// inside a page that is already open, rather than stacking a second
  /// copy of it. Returns whether the handler dealt with it.
  final List<bool Function(String videoId)> _openHandlers = [];

  /// The anchor of last resort, owned here rather than by a widget so
  /// there is always somewhere to draw the player. [activeAnchor] can then
  /// never come back empty-handed, and the player is never torn down for
  /// want of a place to be.
  final NowPlayingAnchor fallbackAnchor = NowPlayingAnchor(isSlot: false);

  late final List<NowPlayingAnchor> _anchors = [fallbackAnchor];

  /// The opaque routes in the navigator, deepest last. Sheets and dialogs
  /// are not opaque and so are not here: the page behind one is still the
  /// page being looked at, and the player stays where it was instead of
  /// leaping somewhere else the moment a sheet opens.
  final List<Route<dynamic>> _pageRoutes = [];

  /// Sheets and dialogs currently open. The player keeps drawing while one
  /// is up -- it must stay visible, and moving it because a sheet opened is
  /// exactly the jumping this design is meant to stop -- but it stops
  /// taking taps, so tapping it dismisses the sheet like any other part of
  /// the barrier.
  final List<Route<dynamic>> _overlayRoutes = [];

  bool get isUnderOverlayRoute => _overlayRoutes.isNotEmpty;

  YoutubePlayerController? get controller => _controller;

  String? get videoId => _videoId;

  /// Whether there is another video after this one in the list it came
  /// from. Bhajans with no video are not in the queue at all.
  bool get hasNext => _index >= 0 && _index + 1 < _queue.length;

  /// Title of what is loaded, shown in the bar.
  String? get title => _title;

  bool get isPlaying => _isPlaying;

  /// True once the video has played to the end — the moment a bhajan page
  /// fills its video card with a native ad.
  bool get hasEnded => _hasEnded;

  /// Whether [videoId] is the video the shared player currently holds.
  bool isCurrent(String? videoId) =>
      videoId != null && videoId == _videoId && _controller != null;

  /// The anchor the player is drawn at: the video card of the page on top
  /// if it is showing one, otherwise that page's bar strip, otherwise the
  /// app-wide fallback at the bottom of the screen. Picking by the topmost
  /// *page* is what keeps the player visible: a route that reserves no
  /// strip of its own still gets the fallback, rather than the player
  /// following an anchor on a page that is no longer being painted.
  NowPlayingAnchor get activeAnchor {
    final topRoute = _pageRoutes.isEmpty ? null : _pageRoutes.last;
    NowPlayingAnchor? slot;
    NowPlayingAnchor? bar;
    for (final anchor in _anchors) {
      if (anchor.route != topRoute || anchor.route == null) continue;
      if (anchor.isSlot) {
        slot = anchor;
      } else {
        bar = anchor;
      }
    }
    return slot ?? bar ?? fallbackAnchor;
  }

  NowPlayingMode get mode {
    if (_controller == null) return NowPlayingMode.hidden;
    return activeAnchor.isSlot ? NowPlayingMode.inline : NowPlayingMode.mini;
  }

  void registerAnchor(NowPlayingAnchor anchor) {
    _anchors.add(anchor);
    _notifyAfterFrame();
  }

  void unregisterAnchor(NowPlayingAnchor anchor) {
    if (anchor == fallbackAnchor) return;
    if (!_anchors.remove(anchor)) return;
    _notifyAfterFrame();
  }

  /// Anchors appear, move and vanish during build and layout, when a
  /// listener cannot be told to rebuild — so they are announced once the
  /// frame they happened in is over.
  bool _anchorNotifyScheduled = false;

  void _notifyAfterFrame() {
    if (_anchorNotifyScheduled) return;
    _anchorNotifyScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _anchorNotifyScheduled = false;
      notifyListeners();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Reported by an anchor when its route or its size is known or changes.
  void updateAnchor(
    NowPlayingAnchor anchor, {
    ModalRoute<dynamic>? route,
    Size? size,
  }) {
    final changed =
        (route != null && route != anchor.route) ||
        (size != null && size != anchor.size);
    if (!changed) return;
    if (route != null) anchor.route = route;
    if (size != null) anchor.size = size;
    _notifyAfterFrame();
  }

  /// Loads [videoId] into the shared player.
  ///
  /// Called by a screen that wants a video played; the caller does not get
  /// a controller back, and must not build a player of its own. Where it is
  /// drawn is decided by [activeAnchor], not here.
  /// Plays [queue] from [index].
  ///
  /// The whole list comes along, not just the one video, so the bar can
  /// carry on to the next bhajan once this one ends and can get back to
  /// whichever bhajan page it is on at the time.
  void play({required List<NowPlayingTrack> queue, required int index}) {
    if (index < 0 || index >= queue.length) return;
    unawaited(_playWhenOnline(queue, index));
  }

  /// Checks there is a connection before any player exists, because the
  /// only thing an offline iframe can do is render white.
  Future<void> _playWhenOnline(List<NowPlayingTrack> queue, int index) async {
    final results = await Connectivity().checkConnectivity();
    if (results.contains(ConnectivityResult.none)) {
      _offlineQueue = queue;
      _offlineIndex = index;
      _offlineVideoId = queue[index].videoId;
      notifyListeners();
      return;
    }
    _clearOffline();
    _queue = queue;
    _start(index);
  }

  /// The offline panel's button. Re-runs the same check rather than
  /// clearing the panel first: still offline means the panel stays exactly
  /// as it is, instead of flashing back to the thumbnail and returning.
  void retryOffline() {
    if (_offlineIndex < 0) return;
    unawaited(_playWhenOnline(_offlineQueue, _offlineIndex));
  }

  void _clearOffline() {
    _offlineVideoId = null;
    _offlineQueue = const [];
    _offlineIndex = -1;
  }

  /// Plays the next video in the list. Nothing to do at the end of it.
  void next() {
    if (!hasNext) return;
    _start(_index + 1);
  }

  void _start(int index) {
    final track = _queue[index];
    final controller = _controller;
    _index = index;
    if (controller == null) {
      final created = YoutubePlayerController.fromVideoId(
        videoId: track.videoId,
        autoPlay: true,
        params: const YoutubePlayerParams(showFullscreenButton: true),
      );
      _controller = created;
      _subscription = created.stream.listen(_onPlayerValue);
      _positionSubscription = created.videoStateStream.listen((state) {
        if (state.position > Duration.zero) _position = state.position;
      });
      WidgetsBinding.instance.addObserver(this);
    } else if (track.videoId != _videoId) {
      _position = Duration.zero;
      _resumeFrom = null;
      unawaited(controller.loadVideoById(videoId: track.videoId));
    } else {
      _resume(controller);
    }
    _videoId = track.videoId;
    _title = track.title;
    _hasEnded = false;
    notifyListeners();
  }

  /// Opens the bhajan the player is on — what tapping the bar does.
  void openPlaying() {
    final videoId = _videoId;
    if (videoId == null) return;
    for (final handler in _openHandlers.reversed) {
      if (handler(videoId)) return;
    }
    if (_index >= 0 && _index < _queue.length) _queue[_index].open();
  }

  void addOpenHandler(bool Function(String videoId) handler) {
    _openHandlers.add(handler);
  }

  void removeOpenHandler(bool Function(String videoId) handler) {
    _openHandlers.remove(handler);
  }

  /// Leaving the app pauses the video, since Android stops media in a
  /// backgrounded WebView. Remember how far in it got: by the time the
  /// user comes back the iframe may have been reloaded, and pressing play
  /// would otherwise start the bhajan again from the beginning.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_controller == null || state == AppLifecycleState.resumed) return;
    if (_position > Duration.zero) _resumeFrom = _position;
  }

  /// Plays, picking up where the video was when the app was last left.
  void _resume(YoutubePlayerController controller) {
    final resumeFrom = _resumeFrom;
    _resumeFrom = null;
    if (resumeFrom != null && resumeFrom > const Duration(seconds: 1)) {
      unawaited(
        controller.seekTo(
          seconds: resumeFrom.inMilliseconds / 1000,
          allowSeekAhead: true,
        ),
      );
    }
    unawaited(controller.playVideo());
  }

  /// Play/pause from the bar's own button, replaying from the start if the
  /// video has already finished.
  void togglePlayPause() {
    final controller = _controller;
    if (controller == null) return;
    if (_hasEnded) {
      replay();
    } else if (_isPlaying) {
      unawaited(controller.pauseVideo());
    } else {
      _resume(controller);
    }
  }

  void replay() {
    final controller = _controller;
    if (controller == null) return;
    _hasEnded = false;
    _resumeFrom = null;
    notifyListeners();
    unawaited(controller.seekTo(seconds: 0, allowSeekAhead: true));
    unawaited(controller.playVideo());
  }

  /// Stops playback and takes the player away completely.
  void stop() {
    final old = _controller;
    if (old == null) return;
    unawaited(old.pauseVideo());
    _subscription?.cancel();
    _subscription = null;
    _positionSubscription?.cancel();
    _positionSubscription = null;
    WidgetsBinding.instance.removeObserver(this);
    _controller = null;
    _videoId = null;
    _title = null;
    _queue = const [];
    _index = -1;
    _position = Duration.zero;
    _resumeFrom = null;
    _clearOffline();
    _isPlaying = false;
    _hasEnded = false;
    notifyListeners();
    // Closed a frame later, once the panel has dropped the player widget:
    // closing a controller whose WebView is still mounted tears it down
    // from under a live platform view.
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(old.close()));
  }

  /// Called by [routeObserver] when the stack of pages changes.
  void onPageRoutesChanged() {
    _resizedAt = DateTime.now();
    notifyListeners();
  }

  /// Whether the player changed size just now, and a pause arriving from it
  /// is therefore that talking, not the user.
  bool get _isResizing {
    final resizedAt = _resizedAt;
    if (resizedAt == null) return false;
    return DateTime.now().difference(resizedAt) <
        const Duration(milliseconds: 700);
  }

  void _onPlayerValue(YoutubePlayerValue value) {
    final state = value.playerState;
    final isPlaying =
        state == PlayerState.playing || state == PlayerState.buffering;
    final hasEnded = state == PlayerState.ended;
    // Moving between the card and the bar is a scale, not a resize, so the
    // YouTube iframe should never see a layout change to report a pause
    // for. This is the backstop, narrow enough that a real tap on pause is
    // never second-guessed.
    if (_isPlaying && !isPlaying && !hasEnded && _isResizing) {
      unawaited(_controller?.playVideo());
      return;
    }
    // The player streams a value per tick; only a change the bar can
    // actually show is worth a rebuild.
    if (isPlaying == _isPlaying && hasEnded == _hasEnded) return;
    _isPlaying = isPlaying;
    _hasEnded = hasEnded;
    notifyListeners();
    if (shouldAutoAdvance(
      hasEnded: hasEnded,
      hasNext: hasNext,
      mode: mode,
      pocketLocked: PocketLock.instance.isLocked,
    )) {
      next();
    }
  }

  /// Whether the end of a track should run straight on to the next one.
  ///
  /// Ending in the bar does, the way a player playing in the background
  /// should. Ending in a bhajan page's own card does not: the reader is sat
  /// on that bhajan looking at it, and the card has its own end-of-video
  /// card to show.
  ///
  /// Unless the pocket lock is on, and then the card's reasoning does not
  /// hold — there is no reader looking at anything, the phone is against a
  /// leg and the lock exists precisely so the sound carries on. The mode is
  /// still `inline` while locked, because locking does not move the player
  /// out of the card it was playing in, so without this a bhajan started
  /// from its own page went quiet at the end of the track and stayed quiet.
  /// That is the one thing the lock is there to prevent.
  ///
  /// A pure function of its four inputs, rather than read off the service's
  /// own state, so the rule can be checked without a YouTube controller and
  /// an iframe.
  @visibleForTesting
  static bool shouldAutoAdvance({
    required bool hasEnded,
    required bool hasNext,
    required NowPlayingMode mode,
    required bool pocketLocked,
  }) {
    if (!hasEnded || !hasNext) return false;
    return mode == NowPlayingMode.mini || pocketLocked;
  }
}

/// Keeps [NowPlayingService._pageRoutes] in step with the navigator.
///
/// Only opaque routes count as pages. A bottom sheet or dialog is not
/// opaque: the page under it is still the one on screen, and the player
/// must not move because one opened.
class _NowPlayingRouteObserver extends NavigatorObserver {
  bool _isPage(Route<dynamic> route) =>
      route is ModalRoute ? route.opaque : true;

  void _add(Route<dynamic> route) {
    final service = NowPlayingService.instance;
    (_isPage(route) ? service._pageRoutes : service._overlayRoutes).add(route);
    service.onPageRoutesChanged();
  }

  void _remove(Route<dynamic> route) {
    final service = NowPlayingService.instance;
    final removed =
        service._pageRoutes.remove(route) ||
        service._overlayRoutes.remove(route);
    if (!removed) return;
    service.onPageRoutesChanged();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _add(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _remove(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _remove(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute != null) _remove(oldRoute);
    if (newRoute != null) _add(newRoute);
  }
}
