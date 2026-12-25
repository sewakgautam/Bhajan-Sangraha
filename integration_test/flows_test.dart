// The flows that need a server, against the LOCAL Firebase emulators and the
// rules in firestore.rules. Never production: every client is pointed at
// 127.0.0.1 before it is first used, main() — ads, push, usage tracking — is
// not run, and the device is in airplane mode. Start it with tool/run_flow_tests.sh.
import 'dart:convert';
import 'dart:io';

import 'package:bhajan_sangraha/firebase_options.dart';
import 'package:bhajan_sangraha/main.dart';
import 'package:bhajan_sangraha/models/bhajan.dart';
import 'package:bhajan_sangraha/models/mandali.dart';
import 'package:bhajan_sangraha/screens/bookmarks_screen.dart';
import 'package:bhajan_sangraha/screens/gita_verse_screen.dart';
import 'package:bhajan_sangraha/screens/mandali_home_screen.dart';
import 'package:bhajan_sangraha/screens/mandali_screen.dart';
import 'package:bhajan_sangraha/screens/mantra_detail_screen.dart';
import 'package:bhajan_sangraha/screens/puja_detail_screen.dart';
import 'package:bhajan_sangraha/screens/search_screen.dart';
import 'package:bhajan_sangraha/services/app_navigator.dart';
import 'package:bhajan_sangraha/services/bookmark_service.dart';
import 'package:bhajan_sangraha/services/deep_link_service.dart';
import 'package:bhajan_sangraha/services/hive_service.dart';
import 'package:bhajan_sangraha/services/mandali_service.dart';
import 'package:bhajan_sangraha/services/my_mandalis.dart';
import 'package:bhajan_sangraha/services/notification_service.dart';
import 'package:bhajan_sangraha/services/prefs_service.dart';
import 'package:bhajan_sangraha/services/sync_service.dart';
import 'package:bhajan_sangraha/widgets/bottom_nav.dart';
import 'package:bhajan_sangraha/widgets/save_button.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const _host = '127.0.0.1'; // forwarded by `adb reverse`

Future<void> _run(WidgetTester tester, int ms) async {
  final end = DateTime.now().add(Duration(milliseconds: ms));
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _until(
  WidgetTester tester,
  Finder what, {
  int seconds = 20,
}) async {
  final end = DateTime.now().add(Duration(seconds: seconds));
  while (what.evaluate().isEmpty) {
    if (DateTime.now().isAfter(end)) fail('never appeared: $what');
    await tester.pump(const Duration(milliseconds: 50));
  }
  await _run(tester, 400);
}

/// Something done from another phone.
Future<void> _elsewhere(
  String method,
  String path, [
  Map<String, Object> fields = const {},
]) async {
  final client = HttpClient();
  final request = await client.openUrl(
    method,
    Uri.parse(
      'http://$_host:8080/v1/projects/bhajan-sangraha-pahadilabs'
      '/databases/(default)/documents/$path',
    ),
  );
  request.headers.set('Authorization', 'Bearer owner');
  if (method == 'PATCH') {
    request.headers.contentType = ContentType.json;
    request.add(utf8.encode(jsonEncode({'fields': fields})));
  }
  expect((await request.close()).statusCode, 200);
  client.close();
}

/// The host watches for this and takes a picture of the whole screen.
Future<void> _shot(WidgetTester tester, String name) async {
  // ignore: avoid_print
  print('FLOW_SHOT $name');
  await _run(tester, 1800);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  final hive = HiveService.instance;
  late final svc = MandaliService.instance; // needs Firebase

  setUpAll(() async {
    // The device is in airplane mode (see run_flow_tests.sh), which the app
    // would rightly take as a reason not to sync.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity'),
          (call) async => call.method == 'check' ? ['wifi'] : null,
        );
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(false);
    FirebaseFirestore.instance.useFirestoreEmulator(
      _host,
      8080,
      automaticHostMapping: false,
    );
    await FirebaseAuth.instance.useAuthEmulator(
      _host,
      9099,
      automaticHostMapping: false,
    );
    FirebaseFunctions.instance.useFunctionsEmulator(
      _host,
      5001,
      automaticHostMapping: false,
    );
    await FirebaseAuth.instance.signOut();
    await hive.init();
    await hive.metaBox.clear();
    await PrefsService.instance.setLocale(const Locale('en'));
  });

  testWidgets('sync', (tester) async {
    final db = FirebaseFirestore.instance;

    // Offline on a first run is a failure, not an empty library.
    await db.disableNetwork();
    await expectLater(SyncService.instance.firstRunSync(), throwsA(anything));
    expect(hive.getLastSyncedAt(), isNull);
    expect(hive.hasBhajans, isFalse);
    expect(await SyncService.instance.forceRefresh(), isFalse);
    await db.enableNetwork();

    // One of the seeded bhajans is malformed; the rest still arrive.
    await SyncService.instance.firstRunSync();
    expect(hive.bhajansById().keys, unorderedEquals(['b1', 'b2', 'b3']));
    expect(hive.shlokCount, 2);

    // Unpublished since: goes. Missing though older than the newest: comes.
    await hive.upsertBhajans([
      Bhajan.fromFirestore('ghost', {
        'title_devanagari': 'g',
        'lyrics_devanagari': 'g',
      }),
      Bhajan.fromFirestore('ghost2', {
        'title_devanagari': 'g',
        'lyrics_devanagari': 'g',
      }),
    ]);
    await SyncService.instance.incrementalSync();
    expect(hive.bhajansById().keys, unorderedEquals(['b1', 'b2', 'b3']));
  });

  testWidgets('a mandali link, from outside the app', (tester) async {
    await tester.pumpWidget(const BhajanSangrahaApp(hasBhajans: true));
    await _run(tester, 2500);
    final link = DeepLinkService.instance.onMandaliCode!;

    link('ZZZZ');
    await _until(tester, find.text('No mandali found with that code'));
    expect(find.byType(BottomNav), findsOneWidget, reason: 'app still there');
    await _shot(tester, 'link_not_found');

    link('TEST');
    await _until(tester, find.byType(AlertDialog));
    await tester.enterText(find.byType(TextField), 'Maya');
    await _shot(tester, 'ask_name');
    await tester.tap(find.text('Ask to join'));
    await _until(tester, find.text('Request sent'));
    await _shot(tester, 'ask_sent');
    await tester.tap(find.text('OK'));
    await _run(tester, 600);
    expect(find.byType(MandaliScreen), findsNothing);
    expect(MyMandalis.instance.ids, isEmpty);

    // Asking twice is the same as asking once.
    link('TEST');
    await _until(tester, find.text('Request sent'));
    await tester.tap(find.text('OK'));
    await _run(tester, 600);

    // On her list as waiting, until Gopal adds her from his phone.
    appNavigatorKey.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const MandaliHomeScreen()),
    );
    await _until(
      tester,
      find.text('Waiting for the representative to add you'),
    );
    await _shot(tester, 'waiting');
    final maya = svc.uid!;
    await _elsewhere('PATCH', 'mandalis/TEST/members/$maya', {
      'name': {'stringValue': 'Maya'},
      'role': {'stringValue': 'member'},
      'position': {'integerValue': '3'},
    });
    await _elsewhere('DELETE', 'mandalis/TEST/requests/$maya');
    await _until(tester, find.text('You joined Test Mandali'));
    await _until(tester, find.text('My mandali'));
    expect(
      find.text('Waiting for the representative to add you'),
      findsNothing,
    );
    await _shot(tester, 'let_in');
    appNavigatorKey.currentState!.pop();
    await _run(tester, 600);
    link('TEST');
    await _until(tester, find.byType(MandaliScreen));
    // Twenty-five kirtans have been held. The next one still shows.
    // At her house by the name she goes by, not as it was copied down.
    await _until(tester, find.text('Sita को घरमा'));
    expect(MyMandalis.instance.ids, ['TEST']);
    await _until(tester, find.text('Maya'));
    await _shot(tester, 'joined');

    // Answering with no connection says so instead of nothing.
    await FirebaseFirestore.instance.disableNetwork();
    await tester.tap(find.byIcon(Icons.check).first);
    await _until(
      tester,
      find.text(
        'Saved on this phone. Everyone will see it once you are online.',
      ),
    );
    await _shot(tester, 'rsvp_offline');
    await FirebaseFirestore.instance.enableNetwork();
    await _run(tester, 1500);

    // The answer can be taken back.
    final answers = FirebaseFirestore.instance.collection(
      'mandalis/TEST/sessions/next/rsvps',
    );
    expect((await answers.get()).docs, hasLength(1));
    await tester.tap(find.text('Remove my answer'));
    await _until(tester, find.text('Your answer was removed'));
    expect(
      (await answers.get(const GetOptions(source: Source.server))).docs,
      isEmpty,
    );
    expect(find.text('Remove my answer'), findsNothing);

    // An ordinary member corrects their own name, and nobody else's.
    await tester.ensureVisible(find.text('Gopal'));
    await tester.tap(find.text('Gopal'));
    await _run(tester, 500);
    expect(find.byType(AlertDialog), findsNothing);
    await tester.ensureVisible(find.text('Maya'));
    await _run(tester, 300);
    await tester.tap(find.text('Maya'));
    await _until(tester, find.byType(AlertDialog));
    await tester.enterText(find.byType(TextField).first, 'Maya Devi');
    await _shot(tester, 'edit_self');
    await tester.tap(find.text('Save'));
    await _until(tester, find.text('Maya Devi को घरमा'));

    appNavigatorKey.currentState!.pop();
    await _run(tester, 800);
    expect(find.byType(BottomNav), findsOneWidget);

    // Back from another tab returns to Home rather than leaving.
    await tester.tap(find.byType(NavigationDestination).at(4));
    await _run(tester, 600);
    await tester.binding.handlePopRoute();
    await _run(tester, 600);
    expect(tester.widget<BottomNav>(find.byType(BottomNav)).currentIndex, 0);
  });

  testWidgets('running a mandali', (tester) async {
    await FirebaseAuth.instance.signOut();
    await FirebaseAuth.instance.signInWithCredential(
      GoogleAuthProvider.credential(
        idToken:
            '{"sub":"rep","email":"rep@example.com","email_verified":true}',
      ),
    );
    final me = svc.uid!;
    final id = await svc.create(
      name: 'क्षि' * 40, // longer than the rules take
      mode: MandaliMode.line,
      adminName: 'Rep',
    );
    final db = FirebaseFirestore.instance.collection('mandalis').doc(id);

    final soon = DateTime.now().add(const Duration(hours: 1));
    expect(
      await svc.addSession(id, scheduledAt: soon, venueLabel: 'Here'),
      isTrue,
    );
    var sessions = (await svc.fetchSessions(id)).sessions;
    expect(sessions.single.effectiveStatus(), SessionStatus.upcoming);
    await svc.setOngoing(id, sessions.single.id);
    sessions = (await svc.fetchSessions(id)).sessions;
    expect(sessions.single.effectiveStatus(), SessionStatus.ongoing);

    // Renamed and rearranged, from the menu.
    await tester.pumpWidget(const BhajanSangrahaApp(hasBhajans: true));
    await _run(tester, 1500);
    appNavigatorKey.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => MandaliScreen(mandaliId: id)),
    );
    await _until(tester, find.byIcon(Icons.more_vert));
    // The bar's own menu: each member has one of these too.
    await tester.tap(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byIcon(Icons.more_vert),
      ),
    );
    await _until(tester, find.text('Edit mandali'));
    await tester.tap(find.text('Edit mandali'));
    await _until(tester, find.byType(AlertDialog));
    await tester.enterText(find.byType(TextField), 'Shiva Mandali');
    await tester.tap(find.text('Random'));
    await _shot(tester, 'edit_mandali');
    await tester.tap(find.text('Save'));
    await _until(tester, find.text('Shiva Mandali'));
    final renamed = (await svc.fetch(id))!;
    expect(renamed.name, 'Shiva Mandali');
    expect(renamed.mode, MandaliMode.random);
    await _shot(tester, 'edited_mandali');

    // Someone else asks and is let in, is made a representative, then is
    // removed — and is no longer one.
    await FirebaseAuth.instance.signOut();
    await FirebaseAuth.instance.signInAnonymously();
    final other = svc.uid!;
    expect(await svc.standing(id), MandaliStanding.none);
    expect(await svc.requestToJoin(id: id, name: 'Other'), isTrue);
    expect(await svc.standing(id), MandaliStanding.waiting);
    await expectLater(svc.approveRequest(id, other), throwsA(anything));
    // And three more, from phones of their own.
    for (final (uid, name) in [
      ('hari', 'Hari'),
      ('rita', 'Rita'),
      ('kabi', 'Kabi'),
    ]) {
      await _elsewhere('PATCH', 'mandalis/$id/requests/$uid', {
        'name': {'stringValue': name},
        'createdAt': {
          'timestampValue': DateTime.now().toUtc().toIso8601String(),
        },
      });
    }
    await _run(tester, 1500);
    await FirebaseAuth.instance.signInWithCredential(
      GoogleAuthProvider.credential(
        idToken:
            '{"sub":"rep","email":"rep@example.com","email_verified":true}',
      ),
    );
    expect(svc.uid, me);

    // In a mandali with no order nobody gets a number.
    appNavigatorKey.currentState!.popUntil((r) => r.isFirst);
    await _run(tester, 600);
    appNavigatorKey.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => MandaliScreen(mandaliId: id)),
    );
    await _until(tester, find.text('Asking to join (4)'));
    await _shot(tester, 'asking');
    await tester.tap(find.text('Add').first);
    await _until(tester, find.text('Other was added'));
    await _until(tester, find.text('Asking to join (3)'));
    expect(
      (await svc.fetchMembers(id)).singleWhere((m) => m.uid == other).position,
      isNull,
    );

    // In a line, two at the same moment get a number each, and answering
    // twice counts once.
    await svc.updateMandali(id, name: 'Shiva Mandali', mode: MandaliMode.line);
    await _until(tester, find.textContaining('goes to the end of the line'));
    await _shot(tester, 'asking_line');
    final numbers = await Future.wait([
      svc.approveRequest(id, 'hari'),
      svc.approveRequest(id, 'rita'),
    ]);
    expect(numbers, unorderedEquals([2, 3]));
    await expectLater(
      svc.approveRequest(id, 'hari'),
      throwsA(isA<RequestGoneException>()),
    );
    expect((await svc.fetch(id))!.memberCount, 4);

    // And a no.
    await _until(tester, find.text('Asking to join (1)'));
    await tester.tap(find.text('Do not add'));
    await _until(tester, find.byType(AlertDialog));
    await _shot(tester, 'decline');
    await tester.tap(find.text('Do not add').last);
    await _until(tester, find.text('Kabi was not added'));
    await _run(tester, 600);
    expect(find.textContaining('Asking to join'), findsNothing);
    await svc.removeMember(id, 'hari');
    await svc.removeMember(id, 'rita');

    await svc.promoteToAdmin(id, other);
    expect((await svc.fetch(id))!.admins, unorderedEquals([me, other]));
    await svc.updateMember(id, other, name: 'Otto', houseLabel: 'Chautari');
    expect(
      (await svc.fetchMembers(id)).singleWhere((m) => m.uid == other).venue,
      'Chautari',
    );
    await svc.removeMember(id, other);
    expect((await svc.fetch(id))!.admins, [me]);
    expect((await svc.fetchMembers(id)).map((m) => m.uid), [me]);

    // Signed-out requests and lists are the rules' business.
    await expectLater(
      FirebaseFirestore.instance
          .collection('mandalis')
          .get(const GetOptions(source: Source.server)),
      throwsA(isA<FirebaseException>()),
    );

    // Offline, deleting says no promptly and leaves everything alone.
    await FirebaseFirestore.instance.disableNetwork();
    await expectLater(svc.deleteMandali(id), throwsA(anything));
    await FirebaseFirestore.instance.enableNetwork();
    expect((await db.get()).data()!.containsKey('deleting'), isFalse);
    await svc.deleteMandali(id);
    expect((await svc.fetchTracked(id)).fromCache, isFalse);
    expect(await svc.fetch(id), isNull);
  });

  testWidgets('bookmarks reach the account', (tester) async {
    final uid = svc.uid!;
    await BookmarkService.instance.add('b1', uid: uid);
    await _run(tester, 1500);
    await hive.bookmarksBox.clear();
    await BookmarkService.instance.reconcile(uid);
    expect(BookmarkService.instance.isBookmarked('b1', uid: uid), isTrue);

    // Another phone on the account removes one and saves another. (The REST
    // call stands in for it: this phone's own Firestore client knows nothing
    // of the change until it asks.)
    final account = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('bookmarks');
    Future<void> elsewhere(String method, String id) =>
        _elsewhere(method, 'users/$uid/bookmarks/$id', {
          'bhajan_id': {'stringValue': id},
        });

    await elsewhere('DELETE', 'b1');
    await elsewhere('PATCH', 'b2');
    await BookmarkService.instance.reconcile(uid);
    expect(BookmarkService.instance.isBookmarked('b1', uid: uid), isFalse);
    expect(BookmarkService.instance.isBookmarked('b2', uid: uid), isTrue);

    // Offline: one saved, one removed. Nothing is lost by failing to sync,
    // and both arrive once online.
    await FirebaseFirestore.instance.disableNetwork();
    await BookmarkService.instance.add('b3', uid: uid);
    await BookmarkService.instance.remove('b2', uid: uid);
    await BookmarkService.instance.reconcile(uid);
    expect(BookmarkService.instance.isBookmarked('b3', uid: uid), isTrue);
    expect(BookmarkService.instance.isBookmarked('b2', uid: uid), isFalse);
    await FirebaseFirestore.instance.enableNetwork();
    await BookmarkService.instance.reconcile(uid);
    final held = await account.get(const GetOptions(source: Source.server));
    expect(held.docs.map((d) => d.id), ['b3']);
    expect(BookmarkService.instance.getAll(uid: uid).single.synced, isTrue);
    expect(hive.getPendingDeletes(), isEmpty);
  });

  testWidgets('every kind of text is found and saved', (tester) async {
    final uid = svc.uid!;
    await tester.pumpWidget(const BhajanSangrahaApp(hasBhajans: true));
    await _run(tester, 1500);
    final nav = appNavigatorKey.currentState!;

    Future<void> saveFrom(String query, String row, Type page) async {
      nav.push(MaterialPageRoute<void>(builder: (_) => const SearchScreen()));
      await _until(tester, find.byType(SearchScreen));
      await tester.enterText(find.byType(TextField), query);
      await _until(tester, find.text(row));
      await _shot(tester, 'search_$page');
      await tester.tap(find.text(row));
      await _until(tester, find.byType(page));
      await tester.tap(find.byType(SaveButton));
      await _until(tester, find.text('Bookmark added'));
      await _shot(tester, 'saved_$page');
      nav.popUntil((r) => r.isFirst);
      await _run(tester, 600);
    }

    await saveFrom('gayatri', 'गायत्री मन्त्र', MantraDetailScreen);
    await saveFrom('गणेश', 'श्री गणेश पूजा', PujaDetailScreen);
    await saveFrom('2.47', 'श्लोक पाठ 47', GitaVerseScreen);
    await _run(tester, 1000);

    // As another phone would get them.
    await hive.bookmarksBox.clear();
    await BookmarkService.instance.reconcile(uid);
    await tester.tap(find.byType(NavigationDestination).at(2));
    await _until(tester, find.byType(BookmarksScreen));
    for (final title in [
      'भजन 3',
      'गायत्री मन्त्र',
      'श्री गणेश पूजा',
      'श्लोक पाठ 47',
    ]) {
      expect(find.text(title), findsOneWidget);
    }
    await _shot(tester, 'bookmarks');
    await tester.tap(find.text('श्लोक पाठ 47'));
    await _until(tester, find.byType(GitaVerseScreen));
    nav.pop();
    await _run(tester, 600);
  });

  testWidgets('tapping the daily verse opens it', (tester) async {
    await tester.pumpWidget(const BhajanSangrahaApp(hasBhajans: true));
    await _run(tester, 1500);
    await showDailyVerse(title: 'DailyVerse', body: 'x', quoteId: 'g2_48');
    // ignore: avoid_print
    print('FLOW_TAP DailyVerse');
    await _until(tester, find.byType(GitaVerseScreen), seconds: 30);
    expect(find.text('श्लोक पाठ 48'), findsOneWidget);
    await _shot(tester, 'verse_from_notification');
    appNavigatorKey.currentState!.pop();
    await _run(tester, 600);
  });

  testWidgets('deleting the account', (tester) async {
    final uid = svc.uid!;
    await tester.pumpWidget(const BhajanSangrahaApp(hasBhajans: true));
    await _run(tester, 1500);
    await tester.tap(find.byType(NavigationDestination).at(4));
    await _until(tester, find.text('Delete account'));
    await _shot(tester, 'settings_account');

    Future<void> delete() async {
      await tester.tap(find.text('Delete account'));
      await _until(tester, find.byType(AlertDialog));
      await _shot(tester, 'delete_question');
      await tester.tap(find.text('Delete account').last);
    }

    // Refused by the server: the account and what is on the phone stay.
    final functions = FirebaseFunctions.instance;
    functions.useFunctionsEmulator(_host, 5999, automaticHostMapping: false);
    await delete();
    await _until(
      tester,
      find.textContaining('could not be deleted'),
      seconds: 100,
    );
    expect(svc.uid, uid);
    expect(BookmarkService.instance.getAll(uid: uid), isNotEmpty);
    await _shot(tester, 'delete_failed');
    await _run(tester, 6000);

    functions.useFunctionsEmulator(_host, 5001, automaticHostMapping: false);
    await delete();
    await _until(
      tester,
      find.text('Your account has been deleted.'),
      seconds: 60,
    );
    expect(FirebaseAuth.instance.currentUser, isNull);
    expect(BookmarkService.instance.getAll(uid: uid), isEmpty);
    expect(find.text('Delete account'), findsNothing);
    await _shot(tester, 'deleted');

    await tester.scrollUntilVisible(
      find.text('Daily Gita verse'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await _run(tester, 400);
    await tester.tap(find.byType(Switch));
    await _run(tester, 600);
    expect(NotificationService.instance.dailyVerseOn, isFalse);
    await _shot(tester, 'verse_off');
  });
}
