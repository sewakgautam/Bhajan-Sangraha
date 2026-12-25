import 'package:bhajan_sangraha/l10n/app_localizations.dart';
import 'package:bhajan_sangraha/services/app_navigator.dart';
import 'package:bhajan_sangraha/services/now_playing_service.dart';
import 'package:bhajan_sangraha/services/pocket_lock.dart';
import 'package:bhajan_sangraha/widgets/mandala_backdrop.dart';
import 'package:bhajan_sangraha/widgets/pocket_lock_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The lock exists so a phone can go in a pocket while a bhajan plays. Two
/// things have to hold or it is worse than nothing: a pocket must not be
/// able to reach the app, and a pocket must not be able to unlock it either
/// — which is why unlocking is a hold and not a tap.
void main() {
  late int taps;

  setUp(() {
    taps = 0;
    PocketLock.instance.unlock();
  });

  tearDown(() => PocketLock.instance.unlock());

  Widget harness({Locale? locale}) => MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: PocketLockOverlay(
      child: Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () => taps++,
            child: const Text('Bhajan'),
          ),
        ),
      ),
    ),
  );

  testWidgets('unlocked, the app works normally', (tester) async {
    await tester.pumpWidget(harness());
    await tester.tap(find.text('Bhajan'));
    await tester.pump();
    expect(taps, 1);
    expect(find.text('Screen locked'), findsNothing);
  });

  testWidgets('locked, nothing underneath can be touched', (tester) async {
    await tester.pumpWidget(harness());
    PocketLock.instance.lock();
    await tester.pump();

    expect(find.text('Screen locked'), findsOneWidget);

    // The button is still there, still painted — and unreachable.
    await tester.tap(find.text('Bhajan'), warnIfMissed: false);
    await tester.pump();
    expect(taps, 0, reason: 'a pocket must not be able to drive the app');
  });

  testWidgets('locked, back does not close the page underneath', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: appNavigatorKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (_, child) => PocketLockOverlay(child: child!),
        home: const Scaffold(body: Text('Home')),
      ),
    );
    appNavigatorKey.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Puja')),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    PocketLock.instance.lock();
    await tester.pump();
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Puja'), findsOneWidget);

    PocketLock.instance.unlock();
    await tester.pump();
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Puja'), findsNothing);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('a tap does not unlock it', (tester) async {
    await tester.pumpWidget(harness());
    PocketLock.instance.lock();
    await tester.pump();

    // A tap is exactly what a pocket produces, so it must not be enough.
    await tester.tap(find.text('Hold to unlock'));
    await tester.pump();
    expect(PocketLock.instance.isLocked, isTrue);
  });

  testWidgets('a short hold does not unlock it either', (tester) async {
    await tester.pumpWidget(harness());
    PocketLock.instance.lock();
    await tester.pump();

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Hold to unlock')),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await gesture.up();
    await tester.pump();

    expect(PocketLock.instance.isLocked, isTrue);
  });

  testWidgets('holding it long enough unlocks, and the app answers again', (
    tester,
  ) async {
    await tester.pumpWidget(harness());
    PocketLock.instance.lock();
    await tester.pump();

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Hold to unlock')),
    );
    await tester.pump(const Duration(milliseconds: 900));
    await gesture.up();
    // Not pumpAndSettle: the lock face breathes and turns a mandala behind
    // itself on purpose, so there is no frame at which everything has
    // stopped. One frame is all the unlock needs.
    await tester.pump();

    expect(PocketLock.instance.isLocked, isFalse);
    expect(find.text('Screen locked'), findsNothing);

    await tester.tap(find.text('Bhajan'));
    await tester.pump();
    expect(taps, 1, reason: 'unlocking has to give the app back');
  });

  testWidgets('its text is not left carrying the no-Material underline', (
    tester,
  ) async {
    await tester.pumpWidget(harness());
    PocketLock.instance.lock();
    await tester.pump();

    // This overlay sits in MaterialApp.builder, above the navigator, where
    // the app has no Material of its own — Scaffold's is inside each route,
    // below it. Text with no Material ancestor resolves against
    // MaterialApp's _errorTextStyle, whose yellow double underline survives
    // being merged with a style that does not name a `decoration`. Every
    // style on the lock face is such a style, so the whole face was
    // underlined in yellow until it got a Material of its own.
    for (final label in const [
      'Screen locked',
      'Hold to unlock',
      'A tap will not do it',
    ]) {
      final rich = tester.widget<RichText>(
        find.descendant(of: find.text(label), matching: find.byType(RichText)),
      );
      expect(
        rich.text.style?.decoration ?? TextDecoration.none,
        TextDecoration.none,
        reason: '"$label" is underlined — the lock face has lost its Material',
      );
    }
  });

  testWidgets('letting go part way resets, so the next hold starts fresh', (
    tester,
  ) async {
    await tester.pumpWidget(harness());
    PocketLock.instance.lock();
    await tester.pump();

    final first = await tester.startGesture(
      tester.getCenter(find.text('Hold to unlock')),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await first.up();
    await tester.pump();
    expect(find.text('Hold to unlock'), findsOneWidget);

    // A second partial hold must not add to the first and let it through.
    final second = await tester.startGesture(
      tester.getCenter(find.text('Hold to unlock')),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await second.up();
    await tester.pump();
    expect(PocketLock.instance.isLocked, isTrue);
  });

  // ------------------------------------------- the mandala and the clock

  /// Every phone this app actually runs on, narrow and short first. The
  /// lock face is a Column of Spacers rather than a scroll view, so there
  /// is no give in it: anything that does not fit is an overflow stripe
  /// across a screen whose whole purpose is to refuse touches, and which
  /// therefore cannot be scrolled, dismissed or tapped out of.
  const sizes = <String, Size>{
    'small (320x568)': Size(320, 568),
    'common (360x640)': Size(360, 640),
    'tall (412x915)': Size(412, 915),
    'large (430x932)': Size(430, 932),
  };

  for (final entry in sizes.entries) {
    testWidgets('the lock face fits on a ${entry.key} screen', (tester) async {
      tester.view.physicalSize = entry.value;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(harness());
      PocketLock.instance.lock();
      await tester.pump();

      expect(
        tester.takeException(),
        isNull,
        reason: 'the lock face overflowed at ${entry.key}',
      );
      // And it is all still there, not silently clipped away.
      expect(find.text('Screen locked'), findsOneWidget);
      expect(find.text('Hold to unlock'), findsOneWidget);
      expect(find.byType(MandalaBackdrop), findsOneWidget);
    });
  }

  testWidgets('the lock face fits in Nepali on the smallest screen', (
    tester,
  ) async {
    // Nepali is the default for this app's users and its sentences wrap to
    // different line counts than the English the tests above use, so the
    // tightest screen has to be checked in it as well.
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(harness(locale: const Locale('ne')));
    PocketLock.instance.lock();
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byType(MandalaBackdrop), findsOneWidget);
  });

  testWidgets('the clock sits on the mandala\'s own centre', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(harness());
    PocketLock.instance.lock();
    await tester.pump();

    final mandala = tester.getRect(find.byType(MandalaBackdrop));
    final clock = tester.getRect(find.byType(FittedBox));

    // Concentric, not merely near each other: the clock is meant to read
    // as the middle of the pattern, and a few pixels out looks like a
    // mistake rather than a choice.
    expect(clock.center.dx, moreOrLessEquals(mandala.center.dx, epsilon: 0.5));
    expect(clock.center.dy, moreOrLessEquals(mandala.center.dy, epsilon: 0.5));
  });

  testWidgets('the clock stays inside the mandala\'s clear ring', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(harness());
    PocketLock.instance.lock();
    await tester.pump();

    final mandala = tester.getRect(find.byType(MandalaBackdrop));
    final clock = tester.getRect(find.byType(FittedBox));

    // _MandalaPainter draws the petals' inner ring at 0.52 of the radius.
    // Every corner of the clock has to fall within that circle, or the
    // time crosses the pattern instead of sitting in it.
    final radius = mandala.shortestSide / 2 * 0.52;
    for (final corner in [
      clock.topLeft,
      clock.topRight,
      clock.bottomLeft,
      clock.bottomRight,
    ]) {
      expect(
        (corner - mandala.center).distance,
        lessThanOrEqualTo(radius),
        reason: 'the clock reaches past the ring it should sit inside',
      );
    }
  });

  testWidgets('locked, the system bars get light icons', (tester) async {
    await tester.pumpWidget(harness());
    PocketLock.instance.lock();
    await tester.pump();

    // The app is edge-to-edge with transparent bars and every screen names
    // its own icon brightness. Without one of its own, this face inherited
    // the light-theme screens' dark icons and drew them on a near-black
    // background — the back gesture pill and the status bar clock vanished.
    final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      find
          .descendant(
            of: find.byType(PocketLockOverlay),
            matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
          )
          .first,
    );

    expect(region.value.systemNavigationBarIconBrightness, Brightness.light);
    expect(region.value.statusBarIconBrightness, Brightness.light);
    // Transparent, not `light`'s own opaque black: _lockBase is a warm
    // near-black and pure black beside it reads as a seam.
    expect(region.value.systemNavigationBarColor, Colors.transparent);
    expect(region.value.statusBarColor, Colors.transparent);
  });

  testWidgets('unlocked, the lock does not dictate the system bars', (
    tester,
  ) async {
    await tester.pumpWidget(harness());
    await tester.pump();

    // The annotation has to come and go with the lock, or every screen in
    // the app would be stuck with the dark face's light icons.
    expect(
      find.descendant(
        of: find.byType(PocketLockOverlay),
        matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
      ),
      findsNothing,
    );
  });

  group('auto-advance while locked', _autoAdvanceTests);

  testWidgets('the mandala is above the unlock dial, not behind it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(harness());
    PocketLock.instance.lock();
    await tester.pump();

    // It used to be a full-screen wash centred on the whole face; the
    // point of the change is that it now occupies the top and the rest of
    // the face sits clear beneath it.
    final mandala = tester.getRect(find.byType(MandalaBackdrop));
    final hold = tester.getRect(find.text('Hold to unlock'));
    expect(mandala.bottom, lessThan(hold.top));
  });
}

/// Locking the screen is how someone keeps a bhajan playing with the phone
/// in a pocket, so the end of a track must not be where the sound stops.
void _autoAdvanceTests() {
  const mini = NowPlayingMode.mini;
  const inline = NowPlayingMode.inline;

  bool advance({
    bool hasEnded = true,
    bool hasNext = true,
    NowPlayingMode mode = inline,
    bool pocketLocked = false,
  }) => NowPlayingService.shouldAutoAdvance(
    hasEnded: hasEnded,
    hasNext: hasNext,
    mode: mode,
    pocketLocked: pocketLocked,
  );

  test('a bhajan locked from its own page runs on to the next one', () {
    // The regression this exists for. Locking does not move the player out
    // of the card it is playing in, so the mode stays `inline` — and the
    // old rule only advanced in `mini`. A bhajan started from its own page
    // therefore went quiet at the end of the track with the phone in a
    // pocket, which is the one thing the lock is there to prevent.
    expect(advance(mode: inline, pocketLocked: true), isTrue);
  });

  test('unlocked, a bhajan page still ends on its own card', () {
    // The reader is sat there looking at it, and the card has an
    // end-of-video card of its own to show.
    expect(advance(mode: inline, pocketLocked: false), isFalse);
  });

  test('the bar runs on whether or not the screen is locked', () {
    expect(advance(mode: mini, pocketLocked: false), isTrue);
    expect(advance(mode: mini, pocketLocked: true), isTrue);
  });

  test('the last bhajan in the list stops, locked or not', () {
    expect(advance(hasNext: false, mode: mini), isFalse);
    expect(advance(hasNext: false, mode: inline, pocketLocked: true), isFalse);
  });

  test('a track that has not ended is never skipped', () {
    // A pause, a buffer or a seek must not be read as the end of a bhajan.
    expect(advance(hasEnded: false, mode: mini), isFalse);
    expect(advance(hasEnded: false, pocketLocked: true), isFalse);
  });
}
