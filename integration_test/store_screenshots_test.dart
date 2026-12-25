// Drives the REAL app screens for the Play Store captures.
//
// Never run by hand: store_assets/capture.py runs it, in airplane mode, and
// answers the handshake below. Safe against production by construction —
//   * auth is a local fake (fake_auth.dart);
//   * Firestore is pointed at a dead address with its network disabled, so
//     the demo mandali only ever exists as local pending writes;
//   * main() is not used, so ads, push, usage tracking and the review
//     prompt are never started.
//
// Handshake: prints `SHOT_READY <name>`, then waits for the host to create
// files/ack_<name>. That lets the host use `adb exec-out screencap`, which
// includes the system bars, instead of a Flutter-only surface grab.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bhajan_sangraha/firebase_options.dart';
import 'package:bhajan_sangraha/main.dart';
import 'package:bhajan_sangraha/models/bhajan.dart';
import 'package:bhajan_sangraha/models/category.dart';
import 'package:bhajan_sangraha/models/devotional_text.dart';
import 'package:bhajan_sangraha/models/gita_quote.dart';
import 'package:bhajan_sangraha/models/mandali.dart';
import 'package:bhajan_sangraha/models/shlok.dart';
import 'package:bhajan_sangraha/screens/bhajan_detail_screen.dart';
import 'package:bhajan_sangraha/screens/bhajan_list_screen.dart';
import 'package:bhajan_sangraha/screens/gita_verse_screen.dart';
import 'package:bhajan_sangraha/screens/mandali_screen.dart';
import 'package:bhajan_sangraha/screens/search_screen.dart';
import 'package:bhajan_sangraha/services/app_navigator.dart';
import 'package:bhajan_sangraha/services/hive_service.dart';
import 'package:bhajan_sangraha/services/prefs_service.dart';
import 'package:bhajan_sangraha/widgets/bottom_nav.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

import 'fake_auth.dart';

late final Directory _files;

Future<void> _host(String name) async {
  // ignore: avoid_print
  print('SHOT_READY $name');
  final ack = File('${_files.path}/ack_$name');
  while (!ack.existsSync()) {
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
  ack.deleteSync();
}

/// Real time, with frames still being drawn. pumpAndSettle would hang on
/// any looping animation.
Future<void> _settle(WidgetTester tester, [int ms = 1800]) async {
  final end = DateTime.now().add(Duration(milliseconds: ms));
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await GoogleFonts.pendingFonts();
  await tester.pump();
}

Future<void> _open(WidgetTester tester, Widget screen) async {
  unawaited(
    appNavigatorKey.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => screen),
    ),
  );
  await _settle(tester);
}

Future<void> _home(WidgetTester tester) async {
  appNavigatorKey.currentState!.popUntil((r) => r.isFirst);
  await _settle(tester, 700);
}

DateTime _nextSaturday(int hour) {
  final now = DateTime.now();
  var days = (DateTime.saturday - now.weekday) % 7;
  if (days < 2) days += 7; // far enough out to show a date, not "today"
  return DateTime(now.year, now.month, now.day + days, hour);
}

/// Everybody here is invented, first names only.
void _seedMandali(
  String id, {
  required String name,
  required String admin,
  required List<(String, String)> people,
  required List<(int, String?, String, String?)> sessions,
  List<String> coming = const [],
  List<String> notComing = const [],
}) {
  // Not awaited: with the network off these never complete. They are local
  // pending writes, which is exactly what the screens' listeners read.
  final doc = FirebaseFirestore.instance.collection('mandalis').doc(id);
  unawaited(
    doc.set({
      'name': name,
      'createdBy': admin,
      'admins': [admin],
      'mode': MandaliMode.line.wire,
      'memberCount': people.length,
    }),
  );
  for (var i = 0; i < people.length; i++) {
    final (uid, who) = people[i];
    unawaited(
      doc.collection('members').doc(uid).set({
        'name': who,
        'role': uid == admin ? 'admin' : 'member',
        'position': i + 1,
      }),
    );
  }
  final first = _nextSaturday(17);
  for (var i = 0; i < sessions.length; i++) {
    final (week, host, venue, note) = sessions[i];
    final at = DateTime(first.year, first.month, first.day + 7 * week, 17);
    unawaited(
      doc.collection('sessions').doc('s$i').set({
        'scheduledAt': Timestamp.fromDate(at),
        'venueLabel': venue,
        'status': SessionStatus.upcoming.wire,
        'isMandir': host == null,
        'hostUid': host,
        'note': note,
        'durationMinutes': 120,
      }),
    );
  }
  final rsvps = doc.collection('sessions').doc('s0').collection('rsvps');
  for (final uid in [...coming, ...notComing]) {
    final who = people.firstWhere((p) => p.$1 == uid).$2;
    unawaited(
      rsvps.doc(uid).set({
        'name': who,
        'status': (coming.contains(uid) ? RsvpStatus.yes : RsvpStatus.no).wire,
      }),
    );
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('store screenshots', timeout: Timeout.none, (tester) async {
    _files = await getApplicationSupportDirectory();
    await _host('seed'); // the host drops corpus.json and the fonts here

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
      ),
    );

    // ------------------------------------------------ isolation, then data
    FirebaseAuthPlatform.instance = FakeAuthPlatform();
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(false);
    FirebaseFirestore.instance.useFirestoreEmulator('127.0.0.1', 9);
    await FirebaseFirestore.instance.disableNetwork();

    final hive = HiveService.instance;
    await hive.init();
    final corpus =
        jsonDecode(File('${_files.path}/corpus.json').readAsStringSync())
            as Map<String, dynamic>;
    List<T> parse<T>(String key, T Function(String, Map<String, dynamic>) f) =>
        [
          for (final d in (corpus[key] as List).cast<Map<String, dynamic>>())
            f(d['id'] as String, {...d}..remove('updated_at')),
        ];
    await hive.upsertBhajans(parse('bhajans', Bhajan.fromFirestore));
    await hive.upsertShloks(parse('shloks', Shlok.fromFirestore));
    await hive.setGitaQuotes(parse('gita_quotes', GitaQuote.fromFirestore));
    await hive.setCategories(parse('categories', Category.fromFirestore));

    final prefs = PrefsService.instance;
    await prefs.setLocale(const Locale('ne'));
    await prefs.setThemeMode(ThemeMode.light);
    // A reader on a tablet turns the text up; so do these.
    final view = tester.view.physicalSize / tester.view.devicePixelRatio;
    final isTablet = view.shortestSide >= 600;
    await prefs.setFontSize(isTablet ? 22 : 18);
    await prefs.setViewMode(ViewMode.both);

    await tester.pumpWidget(const BhajanSangrahaApp(hasBhajans: true));
    await _settle(tester, 4000);

    _seedMandali(
      'DEMO1',
      name: 'श्री राधाकृष्ण भजन मण्डली',
      admin: 'gopal',
      people: const [
        ('gopal', 'गोपाल'),
        ('sita', 'सीता'),
        (demoUid, 'माया'),
        ('hari', 'हरि'),
        ('radha', 'राधा'),
      ],
      sessions: const [
        (0, 'sita', 'सीताको घरमा', null),
        (1, demoUid, 'मायाको घरमा', null),
        (2, null, 'राधाकृष्ण मन्दिर', 'एकादशी विशेष भजन'),
      ],
      coming: const [demoUid],
    );
    _seedMandali(
      'DEMO2',
      name: 'शिव शक्ति भजन मण्डली',
      admin: 'gopal',
      people: const [
        (demoUid, 'माया'),
        ('gopal', 'गोपाल'),
        ('sita', 'सीता'),
        ('hari', 'हरि'),
        ('radha', 'राधा'),
        ('kumar', 'कुमार'),
        ('laxmi', 'लक्ष्मी'),
        ('bishnu', 'विष्णु'),
      ],
      sessions: const [
        (0, demoUid, 'मायाको घरमा', 'साँझको आरतीपछि प्रसाद'),
        (1, 'gopal', 'गोपालको घरमा', null),
        (2, 'sita', 'सीताको घरमा', null),
      ],
      coming: const ['gopal', 'sita', 'hari', 'radha', 'kumar', 'laxmi'],
      notComing: const ['bishnu'],
    );

    final all = hive.bhajansByNumber();
    Widget lyrics(String id) => BhajanDetailScreen(
      bhajans: all.cast<DevotionalText>(),
      initialIndex: all.indexWhere((b) => b.id == id),
    );

    // --------------------------------------------------------------- shots
    // 6, taken first: it uses the device's real status bar, for its genuine
    // airplane icon, before SystemUI's demo mode is switched on for the rest.
    await prefs.setViewMode(ViewMode.devanagari);
    await _open(tester, lyrics('bhajan-033'));
    await _host('06_offline');
    await _home(tester);
    await prefs.setViewMode(ViewMode.both);

    // 1. Both scripts. Scrolled to where one gives way to the other.
    await _open(tester, lyrics('bhajan-038'));
    final ornament = find.descendant(
      of: find.byType(PageView),
      matching: find.text('◆'),
    );
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    final dy = tester.getCenter(ornament.first).dy - screen.height * 0.54;
    if (dy > 0) {
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        Offset(0, -dy),
        warnIfMissed: false,
      );
    }
    await _settle(tester);
    await _host('01_lyrics');

    // 2. A member's view: whose house is next, and the rotation.
    await _home(tester);
    await _open(tester, const MandaliScreen(mandaliId: 'DEMO1'));
    await _host('02_mandali');

    // 3. The library, inside the real shell so the nav bar shows.
    await _home(tester);
    final nav = find.descendant(
      of: find.byType(BottomNav),
      matching: find.byType(NavigationDestination),
    );
    await tester.tap(nav.at(1));
    await _settle(tester);
    expect(find.byType(BhajanListScreen), findsOneWidget);
    await _host('03_list');

    // 4. The host's view: date, time, and who is coming.
    await _open(tester, const MandaliScreen(mandaliId: 'DEMO2'));
    await _host('04_kirtan');

    // 5. Gita 4.7-8 — one of the verses that has its Nepali meaning.
    await _home(tester);
    final chapter = hive.getGitaQuotes().where((q) => q.chapter == 4).toList()
      ..sort((a, b) => a.verse.compareTo(b.verse));
    final verse7 = chapter.indexWhere(
      (q) => q.verse == 7 && q.meaningDevanagari != null,
    );
    expect(chapter[verse7].meaningDevanagari, isNotEmpty);
    await _open(tester, GitaVerseScreen(quotes: chapter, initialIndex: verse7));
    await _host('05_gita');

    // 7. Dark mode, large text.
    await _home(tester);
    await prefs.setViewMode(ViewMode.devanagari);
    await prefs.setFontSize(isTablet ? 32 : 24);
    await ThemeController.instance.setThemeMode(ThemeMode.dark);
    await _open(tester, lyrics('bhajan-067'));
    await _host('07_dark');

    // 8. Search.
    await _home(tester);
    await ThemeController.instance.setThemeMode(ThemeMode.light);
    await _open(tester, const SearchScreen());
    await tester.enterText(find.byType(TextField), 'कृष्ण');
    await _settle(tester);
    FocusManager.instance.primaryFocus?.unfocus();
    await _settle(tester);
    await _host('08_search');
  });
}
