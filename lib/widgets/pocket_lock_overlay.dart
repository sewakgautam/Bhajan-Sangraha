import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../services/app_navigator.dart';
import '../services/now_playing_service.dart';
import '../services/pocket_lock.dart';
import '../services/puja_audio_service.dart';
import 'mandala_backdrop.dart';

/// How long the unlock button must be held.
///
/// Long enough that a pocket lining brushing it cannot finish the gesture,
/// short enough not to feel broken. A tap deliberately does nothing: a tap
/// is precisely what a pocket produces by accident.
const Duration _holdToUnlock = Duration(milliseconds: 800);

/// The lock's own background.
///
/// Not `Colors.black`, and not the theme's background either: this covers
/// the app in both light and dark mode, so it cannot take its colour from
/// the scheme without being a pale sheet over a page somebody has just put
/// in their pocket. A warm near-black, the same family as the dark theme's
/// own background, reads as "off" beside an oil lamp where flat black reads
/// as "broken".
const Color _lockBase = Color(0xFF0D0A08);

/// Swallows every touch while [PocketLock] is on, so the phone can go in a
/// pocket without the app being driven by it.
///
/// Wrapped around the whole app above the navigator (see main.dart), which
/// is what makes it cover the player bar, the navigation bar and any open
/// sheet — anything less and a pocket would still reach what was left out.
///
/// The [Stack] is here whether or not the lock is on, and the listener sits
/// *inside* it rather than around it. That is not tidiness, it is the whole
/// reason the audio survives: [child] is the app's navigator with the shared
/// YouTube player above it, and NowPlayingHost only works while nothing is
/// ever inserted or removed above it (see now_playing_panel.dart). Toggling
/// between `child` and `Stack([child, ...])` changes [child]'s position in
/// the element tree, so Flutter cannot match the old element, tears the
/// subtree down and builds a fresh one — a new Overlay, a new WebView, and
/// a bhajan that stops dead the moment the screen is locked.
///
/// So slot 0 of the Stack holds [child] forever and only slot 1 changes.
/// When unlocked that slot is an empty [SizedBox], which paints nothing and
/// answers no hit test, so the path everyone is on is unaffected.
class PocketLockOverlay extends StatelessWidget {
  const PocketLockOverlay({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Still mounted, still painted and still playing underneath — the
        // lock face above simply takes every touch.
        child,
        Positioned.fill(
          child: ValueListenableBuilder<bool>(
            valueListenable: PocketLock.instance.locked,
            builder: (context, locked, _) =>
                locked ? const _LockFace() : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }
}

class _LockFace extends StatefulWidget {
  const _LockFace();

  @override
  State<_LockFace> createState() => _LockFaceState();
}

/// Holds the back button while the screen is locked.
class _NoBack extends PopEntry<Object?> {
  @override
  final ValueNotifier<bool> canPopNotifier = ValueNotifier(false);
}

class _LockFaceState extends State<_LockFace> with TickerProviderStateMixin {
  final _noBack = _NoBack();
  ModalRoute<Object?>? _heldRoute;

  /// Touches are absorbed below, but back is not a touch: a pocket could
  /// still swipe it, which closed the page under the lock — and closing a
  /// puja stops its audio.
  void _holdBack() {
    Route<Object?>? top;
    appNavigatorKey.currentState?.popUntil((route) {
      top = route;
      return true;
    });
    final route = top;
    if (route is ModalRoute<Object?>) {
      route.registerPopEntry(_noBack);
      _heldRoute = route;
    }
  }

  /// Fills the ring while the finger is down.
  ///
  /// Only draws. The unlock itself stays [_timer]'s, deliberately: a
  /// controller's value advances with the frames the device finds time to
  /// draw, so hanging the gesture on it would make the hold longer on a
  /// phone under load — and this gesture is what stands between a pocket
  /// and the app. The timer fires on 800ms of wall clock whatever the
  /// screen is doing; the ring only makes that visible. Before it there was
  /// no progress shown at all, so a hold a shade too short looked exactly
  /// like a lock that had stopped working.
  late final AnimationController _hold = AnimationController(
    vsync: this,
    duration: _holdToUnlock,
    // Letting go springs back faster than it filled: a slow retreat looks
    // like the gesture is still being considered.
    reverseDuration: const Duration(milliseconds: 220),
  );

  Timer? _timer;

  /// The slow glow behind the glyph. Its only job is to prove the app is
  /// still alive: a dark still screen that absorbs every touch looks
  /// exactly like one that has crashed, and that was the most common thing
  /// to think the first time this lock appeared.
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );

  Timer? _clock;
  late TimeOfDay _now = TimeOfDay.now();

  /// Whether a finger is down *now*.
  ///
  /// Kept beside [_hold] rather than derived from it, because the two
  /// answer different questions. The ring shows how much of the hold is
  /// done and springs back over 220ms when released; the words have to flip
  /// the instant the finger lifts. Reading them off the animation would
  /// leave "Keep holding…" on screen for a fifth of a second after the
  /// hold had already been abandoned.
  bool _holding = false;

  @override
  void initState() {
    super.initState();
    // After the frame: it notifies the app of who handles back, which may
    // not happen during a build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _holdBack();
    });
    // Ten seconds, not one: the display is to the minute, and a locked
    // screen left on during a puja should not wake the CPU every second to
    // redraw the same two digits.
    _clock = Timer.periodic(const Duration(seconds: 10), (_) {
      final now = TimeOfDay.now();
      if (now != _now && mounted) setState(() => _now = now);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Same courtesy as MandalaBackdrop: for some people this kind of motion
    // is not merely unwanted. The hold ring is exempt — it is feedback on a
    // gesture in progress, not decoration.
    final still = MediaQuery.disableAnimationsOf(context);
    if (still && _breath.isAnimating) {
      _breath.stop();
      _breath.value = 0.5;
    } else if (!still && !_breath.isAnimating) {
      _breath.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    final held = _heldRoute;
    if (held != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (held.isActive) held.unregisterPopEntry(_noBack);
        _noBack.canPopNotifier.dispose();
      });
    }
    _clock?.cancel();
    _timer?.cancel();
    _hold.dispose();
    _breath.dispose();
    super.dispose();
  }

  void _startHold() {
    setState(() => _holding = true);
    _hold.forward();
    _timer = Timer(_holdToUnlock, () {
      if (!mounted) return;
      _timer = null;
      PocketLock.instance.unlock();
    });
  }

  void _cancelHold() {
    // Null once it has fired, and then there is nothing to undo: reversing
    // the ring would animate it back down over a screen that is gone.
    if (_timer == null) return;
    _timer!.cancel();
    _timer = null;
    if (_holding) setState(() => _holding = false);
    _hold.reverse();
  }

  /// What is making sound, so a glance through a pocket shows the lock did
  /// not also stop the bhajan. Null when nothing is playing — the lock is
  /// just as useful while reading lyrics, and then there is nothing to say.
  String? _playingLabel(AppLocalizations l10n) {
    if (PujaAudioService.instance.isPlaying) return l10n.pocketLockPuja;
    final np = NowPlayingService.instance;
    if (np.videoId != null) return np.title;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final gold = scheme.tertiary;
    final label = _playingLabel(l10n);

    // Capped against BOTH axes. Width alone overflows a narrow phone;
    // height alone lets a tall one take a mandala so large that the hold
    // dial and its instructions no longer fit under it, and this Column
    // has Spacers rather than a scroll view, so running out of room would
    // be an overflow stripe across a screen nobody can touch to dismiss —
    // the one screen in the app where an overflow cannot be scrolled or
    // tapped away from.
    //
    // 0.32 rather than a larger share: the rest of the face is about 350dp
    // of fixed height (the 168dp dial, its label, the body text and the
    // footer), and at 0.36 that came to 11 pixels more than a 320x568
    // screen has. The height tests below are what found that, and are
    // there to find it again if anything here grows.
    final screen = MediaQuery.sizeOf(context);
    final mandalaSide = math.min(screen.width * 0.95, screen.height * 0.32);

    // Material, because this sits in `MaterialApp.builder` — above the
    // navigator, where the app has no Material of its own: Scaffold
    // provides the only other one and that is inside each route, below
    // here. Without an ancestor, every Text on this face resolved against
    // MaterialApp's `_errorTextStyle`, and since none of the styles below
    // names a `decoration`, the merge kept its yellow double underline.
    // That is Flutter saying "this text has no Material", and it was
    // drawing it under the clock and every label on the lock. The player
    // bar wraps itself for the same reason (now_playing_panel.dart).
    //
    // transparency so it contributes the text defaults and nothing else —
    // the gradient below paints this screen, and a Material with a colour
    // would cover it.
    // The app is edge-to-edge with transparent system bars (see main.dart),
    // and each screen names its own icon brightness through an
    // AnnotatedRegion. This face had none, so while locked the status bar
    // and the navigation bar kept whatever the screen UNDERNEATH had asked
    // for — and most of them are light-theme screens asking for dark icons
    // to sit on cream. Over this near-black face that is black on black:
    // the back gesture pill and the clock simply disappeared.
    //
    // It wins over the screen below because annotations are found in
    // reverse paint order and this overlay is painted above the navigator.
    // It is also declarative, so unlocking restores whatever the screen
    // underneath asks for without this having to remember and put back.
    //
    // Transparent rather than `light`'s own opaque black navigation bar:
    // _lockBase is a warm near-black, and pure black beside it reads as a
    // seam across the bottom rather than as the same surface.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // The absorber, and the one surface under everything else. Warm
            // near-black rather than flat black: this is looked at in a dim
            // room beside a lamp, and pure black reads as a dead screen.
            AbsorbPointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.35),
                    radius: 1.1,
                    colors: [
                      Color.lerp(_lockBase, scheme.secondary, 0.22)!,
                      _lockBase,
                    ],
                  ),
                ),
              ),
            ),
            // The mandala is no longer a wash behind the whole face. It sits
            // at the top with the clock in its middle, so it frames the time
            // rather than drifting behind everything else.
            //
            // Which is also why it moved into the Column: the ring and the
            // digits have to share a centre exactly, and the only way to be
            // sure of that is to put them in one square and centre both in
            // it. Laying the mandala out separately and nudging the clock to
            // meet it would come apart on the next screen size.
            SafeArea(
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  _MandalaClock(
                    side: mandalaSide,
                    time: _now.format(context),
                    gold: gold,
                  ),
                  const SizedBox(height: 2),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      l10n.pocketLockTitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.6,
                        color: gold.withValues(alpha: 0.95),
                      ),
                    ),
                  ),
                  const Spacer(flex: 2),
                  if (label != null && label.isNotEmpty) ...[
                    _PlayingChip(label: label),
                    const SizedBox(height: 28),
                  ],
                  // The hold target, and the only thing on screen above the
                  // absorber that answers a finger. Deliberately large and
                  // centred: it has to be findable by someone pulling the
                  // phone out of a pocket without looking at it properly.
                  //
                  // The words are inside it, not under it. They name the
                  // gesture, so they are the first thing a thumb goes for —
                  // and while they sat outside the Listener, pressing them
                  // did nothing at all.
                  Semantics(
                    button: true,
                    label: l10n.pocketLockHoldToUnlock,
                    child: Listener(
                      onPointerDown: (_) => _startHold(),
                      onPointerUp: (_) => _cancelHold(),
                      onPointerCancel: (_) => _cancelHold(),
                      // Opaque, so the gap between the dial and its label is
                      // part of the target rather than a dead stripe through
                      // the middle of it.
                      behavior: HitTestBehavior.opaque,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedBuilder(
                            animation: Listenable.merge([_hold, _breath]),
                            builder: (context, _) => _HoldDial(
                              progress: _hold.value,
                              breath: _breath.value,
                              gold: gold,
                              accent: scheme.primary,
                            ),
                          ),
                          const SizedBox(height: 26),
                          Text(
                            _holding
                                ? l10n.pocketLockHolding
                                : l10n.pocketLockHoldToUnlock,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.4,
                              color: _holding
                                  ? Colors.white
                                  : Colors.white.withValues(alpha: 0.82),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 280),
                    child: Text(
                      l10n.pocketLockBody,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.55,
                        color: Colors.white.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                  const Spacer(flex: 2),
                  Text(
                    l10n.pocketLockTapWontDoIt,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.34),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The time, held in the clear centre of a slowly turning mandala.
///
/// The two are one square, both centred in it, so the digits land on the
/// mandala's own axis whatever size the square is.
class _MandalaClock extends StatelessWidget {
  const _MandalaClock({
    required this.side,
    required this.time,
    required this.gold,
  });

  final double side;
  final String time;
  final Color gold;

  /// The ring the petals spring from, as a fraction of the mandala's
  /// diameter — see `_MandalaPainter`, which draws at 0.30, 0.52 and 0.78
  /// of the radius. This is the edge of the clear middle, and the circle
  /// the clock has to stay inside.
  static const double _clearRing = 0.52;

  @override
  Widget build(BuildContext context) {
    final clear = side * _clearRing;
    return SizedBox.square(
      dimension: side,
      child: Stack(
        alignment: Alignment.center,
        children: [
          MandalaBackdrop(
            color: gold.withValues(alpha: 0.16),
            // Square box, so these three together centre the ring in it
            // rather than hanging it off the right edge as the home
            // screen's header wants.
            heightFraction: 1.0,
            rightInset: 0,
            topInset: 0,
            // The 0.30 ring would run straight through the digits.
            showInnerCircle: false,
            // Slow: this can be on screen for a whole puja, and nothing
            // here is being read while it turns.
            period: const Duration(seconds: 160),
          ),
          // A box that fits inside the clear circle rather than the square
          // around it: half of 0.88 and half of 0.40 put the corners at
          // 0.48 of the diameter from the centre, just inside the ring.
          //
          // scaleDown rather than a chosen font size, because the width of
          // the time is not ours to predict — a 12-hour locale renders
          // "10:30 PM", and Devanagari digits are wider than Latin ones.
          // Whatever it is, it shrinks to fit instead of crossing the ring.
          SizedBox(
            width: clear * 0.88,
            height: clear * 0.40,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                time,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 46,
                  height: 1,
                  fontWeight: FontWeight.w200,
                  letterSpacing: 1,
                  color: Colors.white.withValues(alpha: 0.9),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The lock glyph, its breathing halo, and the arc that fills while held.
class _HoldDial extends StatelessWidget {
  const _HoldDial({
    required this.progress,
    required this.breath,
    required this.gold,
    required this.accent,
  });

  /// 0 to 1 across [_holdToUnlock].
  final double progress;
  final double breath;
  final Color gold;
  final Color accent;

  static const double _size = 168;

  @override
  Widget build(BuildContext context) {
    // The halo fades out as the ring fills: two glows competing for the
    // same circle just muddies both.
    final halo = (1 - progress) * (0.10 + 0.07 * breath);
    return SizedBox.square(
      dimension: _size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  accent.withValues(alpha: halo),
                  Colors.transparent,
                ],
              ),
            ),
            child: const SizedBox.square(dimension: _size),
          ),
          CustomPaint(
            size: const Size.square(_size),
            painter: _HoldRingPainter(
              progress: progress,
              track: gold.withValues(alpha: 0.2),
              fill: Color.lerp(gold, accent, progress)!,
            ),
          ),
          Icon(
            progress > 0.02 ? Icons.lock_open_outlined : Icons.lock_outline,
            size: 34,
            color: Color.lerp(
              gold,
              Colors.white,
              progress,
            )!.withValues(alpha: 0.75 + 0.25 * progress),
          ),
        ],
      ),
    );
  }
}

class _HoldRingPainter extends CustomPainter {
  const _HoldRingPainter({
    required this.progress,
    required this.track,
    required this.fill,
  });

  final double progress;
  final Color track;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 3.0;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawOval(rect, base);

    if (progress <= 0) return;
    // From the top, clockwise, so it reads as something filling up.
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke + 1
        ..strokeCap = StrokeCap.round
        ..color = fill,
    );
  }

  @override
  bool shouldRepaint(_HoldRingPainter old) =>
      old.progress != progress || old.fill != fill || old.track != track;
}

/// What is playing, with bars that move — a still dot on a screen that
/// takes no touches does not say "still going", which is the one thing
/// this chip exists to say.
class _PlayingChip extends StatefulWidget {
  const _PlayingChip({required this.label});

  final String label;

  @override
  State<_PlayingChip> createState() => _PlayingChipState();
}

class _PlayingChipState extends State<_PlayingChip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bars = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still && _bars.isAnimating) {
      _bars.stop();
      _bars.value = 0.5;
    } else if (!still && !_bars.isAnimating) {
      _bars.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _bars.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _bars,
            builder: (context, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final phase in const [0.0, 0.45, 0.8])
                  Padding(
                    padding: const EdgeInsets.only(right: 2.5),
                    child: _Bar(value: (_bars.value + phase) % 1.0),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 9),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 210),
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value});

  /// 0 to 1; mapped onto a triangle so each bar rises and falls.
  final double value;

  @override
  Widget build(BuildContext context) {
    final t = value < 0.5 ? value * 2 : (1 - value) * 2;
    return SizedBox(
      width: 3,
      height: 13,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          width: 3,
          height: 4 + 9 * t,
          decoration: const BoxDecoration(
            color: Color(0xFF7ED492),
            borderRadius: BorderRadius.all(Radius.circular(2)),
          ),
        ),
      ),
    );
  }
}
