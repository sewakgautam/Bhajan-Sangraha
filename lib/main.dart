import 'dart:async';
import 'dart:ui';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart' show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'firebase_options.dart';
import 'l10n/app_localizations.dart';
import 'screens/bhajan_list_screen.dart';
import 'screens/bookmarks_screen.dart';
import 'screens/gita_quotes_screen.dart';
import 'screens/home_screen.dart';
import 'screens/mandali_home_screen.dart';
import 'screens/mandali_scan_screen.dart';
import 'screens/mandali_screen.dart';
import 'services/deep_link_service.dart';
import 'services/my_mandalis.dart';
import 'services/join_requests.dart';
import 'services/mandali_background.dart';
import 'services/mandali_reminder_service.dart';
import 'screens/settings_screen.dart';
import 'screens/splash_screen.dart';
import 'services/ad_service.dart';
import 'services/app_navigator.dart';
import 'services/auth_service.dart';
import 'widgets/pocket_lock_overlay.dart';
import 'services/identity_transfer.dart';
import 'services/bookmark_service.dart';
import 'services/feedback_service.dart';
import 'services/festival_service.dart';
import 'services/hive_service.dart';
import 'services/notification_service.dart';
import 'services/notification_taps.dart';
import 'services/now_playing_service.dart';
import 'services/prefs_service.dart';
import 'services/reconnect_service.dart';
import 'services/sync_service.dart';
import 'services/review_prompt.dart';
import 'services/usage_tracker.dart';
import 'theme/app_theme.dart';
import 'widgets/banner_ad_widget.dart';
import 'widgets/bottom_nav.dart';
import 'widgets/update_prompt.dart';
import 'widgets/feedback_dialog.dart';
import 'widgets/now_playing_panel.dart';

void main() {
  // Catches anything that reaches neither FlutterError.onError (framework
  // errors) nor PlatformDispatcher.onError (platform-dispatched async
  // errors) — e.g. errors thrown outside a Flutter callback. Firebase isn't
  // guaranteed to be initialized yet when one of these fires, so guard the
  // Crashlytics call.
  //
  // WidgetsFlutterBinding.ensureInitialized() and runApp() must run in this
  // same zone — calling ensureInitialized() outside runZonedGuarded (even
  // as the very first line of main()) trips Flutter's "Zone mismatch"
  // assertion, since the binding then belongs to the root zone while runApp
  // runs in this one.
  runZonedGuarded(
    () {
      final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();

      // The bundled Poppins is under the Open Font License, which asks for
      // its text to travel with it.
      LicenseRegistry.addLicense(() async* {
        yield LicenseEntryWithLineBreaks(const [
          'Poppins',
        ], await rootBundle.loadString('assets/google_fonts/OFL.txt'));
      });

      // Draw behind the status and navigation bars.
      //
      // MainActivity already calls enableEdgeToEdge(), and targetSdk 36
      // means Android 15 enforces it regardless — but Flutter's default
      // SystemUiMode puts the app back above the navigation bar, so without
      // this the window is edge-to-edge and the app is not, which is the
      // mismatch Play Console reports as "Edge-to-edge may not display for
      // all users".
      //
      // Transparent bars rather than a scrim: screens set their own icon
      // brightness through AnnotatedRegion (see home_screen), and a
      // translucent system scrim over a maroon band reads as a dirty stripe.
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      SystemChrome.setSystemUIOverlayStyle(
        const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarDividerColor: Colors.transparent,
        ),
      );

      // Keeps the OS splash up past Flutter's first frame so there's no blank
      // flash before our own splash below takes over.
      FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);
      runApp(const _AppBootstrap());
    },
    (error, stack) {
      if (Firebase.apps.isNotEmpty) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      } else {
        debugPrint('Uncaught error before Firebase init: $error\n$stack');
      }
    },
  );
}

/// Renders our exact splash image as Flutter's first frame, then swaps to the
/// real app once ready. Needed because Android 12+'s native splash API can
/// only show a small centered icon on a color — never an arbitrary fullscreen
/// image — so relying on the OS splash alone means most devices never see
/// the actual designed splash image at all.
class _AppBootstrap extends StatefulWidget {
  const _AppBootstrap();

  @override
  State<_AppBootstrap> createState() => _AppBootstrapState();
}

class _AppBootstrapState extends State<_AppBootstrap> {
  bool _ready = false;
  bool _hasBhajans = false;
  bool _storageFailed = false;

  @override
  void initState() {
    super.initState();
    // Our splash below is now Flutter's first frame — hand off from the OS
    // splash to it immediately rather than waiting on init.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => FlutterNativeSplash.remove(),
    );
    // Devotees read lyrics or watch an aarti video for minutes without
    // touching the screen — keep the display on for as long as the app is
    // in the foreground instead of letting the OS dim/lock it.
    unawaited(WakelockPlus.enable());
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    // Runs alongside init rather than after it, so we never wait longer than
    // necessary — total splash time is max(init time, 2s), not init time + 2s.
    final minSplashDuration = Future<void>.delayed(const Duration(seconds: 2));

    // ThemeController, LocaleController and CalendarController read Hive
    // synchronously the
    // instant BhajanSangrahaApp first builds (see below), so Hive must be
    // ready before anything else runs — kept outside the try block below so
    // an unrelated failure there (flaky network on the update check or
    // Firestore) can never leave it uninitialized and take the whole app
    // down with it.
    MandaliBackground.instance.answerForApp();
    try {
      await HiveService.instance.init();
    } catch (error) {
      // No storage at all: a full disk, almost always. Nothing in the app
      // works without it, so say so — this used to be a splash screen that
      // simply never went away.
      debugPrint('Local storage failed to open: $error');
      if (mounted) setState(() => _storageFailed = true);
      return;
    }
    await HiveService.instance.migrateBookmarksIfNeeded();
    // Before anything reads the bhajan corpus: on a phone upgrading across
    // the shlok split, the stale copies have to be gone by the time the
    // home screen picks "today's bhajan" from it.
    await HiveService.instance.purgeMigratedShloksIfNeeded();

    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      // Routes framework errors (widget build/layout/paint) to Crashlytics
      // as fatal from here on. Must come after Firebase init since
      // Crashlytics needs a live app to report through.
      FlutterError.onError =
          FirebaseCrashlytics.instance.recordFlutterFatalError;
      PlatformDispatcher.instance.onError = (error, stack) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
        return true;
      };

      unawaited(AdService.instance.initialize());
      MandaliBackground.instance.appReady();
      try {
        await FestivalService.instance.loadFestivals();
      } catch (e) {
        // A greeting on the home screen. Not worth the rest of startup.
        debugPrint('Festivals not loaded: $e');
      }
      unawaited(NotificationService.instance.init());
      // Signs the device in anonymously if it has no identity, so there is
      // something to count installs by — see UsageTracker. Not awaited:
      // startup must not wait on it, and it recovers on the next launch if
      // the phone is offline now.
      unawaited(UsageTracker.instance.start());
      unawaited(ReviewPrompt.start());
      unawaited(FeedbackService.instance.init());

      final hasBhajans = HiveService.instance.hasBhajans;
      if (hasBhajans) {
        unawaited(SyncService.instance.incrementalSync());
      }

      // A sign-in that had to abandon an anonymous uid moves that uid's
      // mandali membership across in two legs, and the second leg can be
      // cut short by a dropped connection or the app being killed. Nothing
      // was deleted when that happened, so finishing it here is all that is
      // needed. Does nothing in the normal case.
      unawaited(IdentityTransfer.instance.claimPendingIfAny());

      // Bookmarks saved or removed without a connection go up the moment
      // there is one, and changes from the account's other phones come down.
      ReconnectService.instance.start(() {
        final uid = AuthService.instance.accountUid;
        if (uid != null) unawaited(BookmarkService.instance.reconcile(uid));
      });

      final currentUser = AuthService.instance.currentUser;
      if (currentUser != null) {
        unawaited(BookmarkService.instance.reconcile(currentUser.uid));
        // Awaited (unlike the bookmark reconcile above) so Settings and the
        // bhajan detail screen read the account's font size on their very
        // first build instead of flashing the device's last local value.
        // For a moment only: on a poor connection this one setting used to
        // keep the whole app behind the splash screen. A late answer is
        // still saved, and used from the next screen on.
        await PrefsService.instance
            .syncFontSizeOnSignIn(currentUser.uid)
            .timeout(const Duration(seconds: 2), onTimeout: () {});
      }

      await minSplashDuration;
      if (!mounted) return;
      setState(() {
        _hasBhajans = hasBhajans;
        _ready = true;
      });
    } catch (error, stack) {
      // A failure anywhere above (bad festivals.json, Firebase init failure,
      // a flaky network call, ...) used to leave the app stuck on the splash
      // image forever with nothing recorded anywhere. Report it, then still
      // let the user through — RootShell/SplashScreen already handle an
      // empty or failed data state on their own. Hive itself is guaranteed
      // ready by this point (initialized above, outside this try block).
      if (Firebase.apps.isNotEmpty) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      }
      await minSplashDuration;
      if (!mounted) return;
      setState(() {
        // What is on the phone is still on the phone. Assuming otherwise
        // sent people to a download screen they could not get past offline.
        _hasBhajans = HiveService.instance.hasBhajans;
        _ready = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Must not touch the Theme/Locale/Calendar controllers before Hive is
    // ready —
    // they read from it synchronously on first access — so this stays a
    // plain, self-contained MaterialApp until _ready flips.
    if (_storageFailed) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Both languages: which one was chosen is in the storage
                  // that could not be opened.
                  const Text(
                    'एप खोल्न सकिएन। फोनमा खाली ठाउँ छ कि छैन हेर्नुहोस्।\n\n'
                    'The app could not start. Check that the phone has free '
                    'storage space.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () {
                      setState(() => _storageFailed = false);
                      _bootstrap();
                    },
                    child: const Text('फेरि प्रयास गर्नुहोस् / Retry'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (!_ready) {
      return const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: SizedBox.expand(
            child: Image(
              image: AssetImage('assets/splash.webp'),
              fit: BoxFit.cover,
            ),
          ),
        ),
      );
    }
    return BhajanSangrahaApp(hasBhajans: _hasBhajans);
  }
}

class BhajanSangrahaApp extends StatelessWidget {
  const BhajanSangrahaApp({super.key, required this.hasBhajans});

  final bool hasBhajans;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        ThemeController.instance,
        LocaleController.instance,
        // Switching calendar has to redraw every date already on screen,
        // not just the ones on screens built after the change.
        CalendarController.instance,
      ]),
      builder: (context, _) {
        return MaterialApp(
          title: 'Bhajan Sangraha',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: ThemeController.instance.mode,
          locale: LocaleController.instance.locale,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          // Mounts the app's one YouTube player above the navigator, where a
          // route change cannot tear it down -- the player keeps going, and
          // collapses to a bar, while the user browses. See [NowPlayingHost].
          // One place to keep content clear of the system bars, instead of
          // a SafeArea in each of the eighteen screens that scroll.
          //
          // The app draws edge-to-edge now, so without this a pushed list
          // runs under the gesture bar and its last row sits behind it.
          // top is left alone deliberately: AppBar and the pinned header in
          // home_screen already inset themselves, and padding here as well
          // would double it.
          //
          // SafeArea also removes the inset it consumed from MediaQuery, so
          // the shell's NavigationBar — which insets itself too — stops
          // adding its own and the gap is applied exactly once.
          //
          // ColoredBox because the strip this frees up behind the gesture
          // bar is outside the Scaffold and would otherwise paint black.
          builder: (context, child) => ColoredBox(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: SafeArea(
              top: false,
              // Outside the SafeArea's child but inside nothing else: the
              // pocket lock has to cover the player bar and the navigation
              // bar too, or a pocket still reaches whatever is left out.
              child: PocketLockOverlay(
                child: NowPlayingHost(child: child!),
              ),
            ),
          ),
          navigatorKey: appNavigatorKey,
          navigatorObservers: [NowPlayingService.routeObserver],
          home: hasBhajans ? const RootShell() : const SplashScreen(),
        );
      },
    );
  }
}

class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell>
    with MandaliLinkHandler<RootShell> {
  int _index = 0;

  /// A link can arrive before the Navigator is ready, and two can arrive in
  /// quick succession; this keeps one join flow at a time.
  bool _handlingLink = false;

  @override
  void initState() {
    super.initState();
    startMandaliLinks();
    // Re-sync on every app open as well as on the background schedule: if
    // the representative changed something an hour ago, the person opening
    // the app now should not wait for the next background pass.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _syncMandaliReminders(),
    );
    // Checked once per RootShell lifetime (app open), after the first
    // frame so the dialog never competes with the initial route transition.
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowPrompts());
    NotificationTaps.pending.addListener(_openTapped);
    WidgetsBinding.instance.addPostFrameCallback((_) => _openTapped());
  }

  /// Opens what a tapped notification was about.
  void _openTapped() {
    final payload = NotificationTaps.pending.value;
    if (payload == null || !mounted) return;
    NotificationTaps.pending.value = null;
    final verse = NotificationTaps.gitaIdOf(payload);
    final mandali = NotificationTaps.mandaliIdOf(payload);
    if (verse != null) {
      Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => gitaScreenAt(verse)));
    } else if (mandali != null) {
      unawaited(_openTappedMandali(mandali));
    }
  }

  Future<void> _openTappedMandali(String id) async {
    // "You were added" can be tapped before this phone has found that out.
    if (JoinRequests.instance.isWaiting(id)) {
      await JoinRequests.instance.reconcile();
      unawaited(_syncMandaliReminders());
    }
    // Left since, and it would ask to join again.
    if (!mounted || !MyMandalis.instance.has(id)) return;
    await openMandali(id);
  }

  Future<void> _syncMandaliReminders() async {
    if (MyMandalis.instance.ids.isEmpty && JoinRequests.instance.all.isEmpty) {
      return;
    }
    // Registered first: it is what tries again if the sync below fails.
    await MandaliBackground.instance.start();
    try {
      await MandaliReminderService.instance.sync();
    } catch (e) {
      debugPrint('Reminder sync on open failed: $e');
    }
  }

  @override
  Future<void> openMandali(String code) async {
    if (_handlingLink) return;
    _handlingLink = true;
    try {
      // If this device is already in the mandali, go straight there rather
      // than asking for a name again.
      if (MyMandalis.instance.has(code)) {
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => MandaliScreen(mandaliId: code)),
        );
        return;
      }
      if (!mounted) return;
      final joined = await joinFlow(context, code);
      if (joined == null || !joined.member || !mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => MandaliScreen(mandaliId: joined.id)),
      );
    } finally {
      _handlingLink = false;
    }
  }

  @override
  void dispose() {
    NotificationTaps.pending.removeListener(_openTapped);
    DeepLinkService.instance.dispose();
    super.dispose();
  }

  /// At most one dialog per app open. The update offer goes first: it is
  /// the only one of the two that cannot wait for a better moment, and two
  /// dialogs in a row on one launch is a pile-on.
  Future<void> _maybeShowPrompts() async {
    if (await maybeShowUpdatePrompt(context)) return;
    if (!mounted) return;
    await _maybeShowFeedbackPrompt();
  }

  Future<void> _maybeShowFeedbackPrompt() async {
    if (!mounted || !FeedbackService.instance.shouldPrompt) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const FeedbackDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Order must match BottomNav's destinations exactly. Gita is no longer
    // here — it is a row inside the More tab.
    const screens = [
      HomeScreen(),
      BhajanListScreen(),
      BookmarksScreen(),
      MandaliHomeScreen(),
      SettingsScreen(),
    ];

    // Back from another tab goes Home first, and only Home leaves the app.
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _index = 0);
      },
      child: Scaffold(
      body: screens[_index],
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Reserves the strip the collapsed player docks into, directly
          // above the banner and the navigation bar. Zero-height while
          // nothing is playing. The player itself lives above the navigator
          // (see [NowPlayingHost]) so it survives route changes.
          const NowPlayingDock(),
          // Only the tabs that have no banner of their own.
          //
          // The banner is a large anchored adaptive one — roughly 100dp,
          // and that is the size AdMob's current API returns; the smaller
          // variant is deprecated, and clipping an ad to fit would breach
          // AdMob's policy that a served ad be fully visible. So the only
          // honest lever is where it appears.
          //
          // Home (0) and Mandali (3) each place their own at the end of
          // their content, where it costs nothing until somebody scrolls
          // to it. Leaving the pinned one up as well put TWO banners on
          // screen at once — visually heavy, and stacking duplicate units
          // on one screen is the kind of thing AdMob takes a dim view of.
          // One banner per screen.
          if (_index != 0 && _index != 3) const BannerAdWidget(),
          BottomNav(
            currentIndex: _index,
            onTap: (index) => setState(() => _index = index),
          ),
        ],
      ),
    ),
    );
  }
}
