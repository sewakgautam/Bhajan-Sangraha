import 'package:bhajan_sangraha/l10n/app_localizations.dart';
import 'package:bhajan_sangraha/services/pocket_lock.dart';
import 'package:bhajan_sangraha/widgets/pocket_lock_overlay.dart';
import 'package:flutter/material.dart';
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

  Widget harness() => MaterialApp(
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
    await tester.pumpAndSettle();

    expect(PocketLock.instance.isLocked, isFalse);
    expect(find.text('Screen locked'), findsNothing);

    await tester.tap(find.text('Bhajan'));
    await tester.pump();
    expect(taps, 1, reason: 'unlocking has to give the app back');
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
}
