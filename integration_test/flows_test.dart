// The flows that need a server, against the LOCAL Firebase emulators and the
// rules in firestore.rules. Never production: every client is pointed at
// 127.0.0.1 before it is first used, main() — ads, push, usage tracking — is
// not run, and the device is in airplane mode. Start it with tool/run_flow_tests.sh.
import 'dart:io';

import 'package:bhajan_sangraha/firebase_options.dart';
import 'package:bhajan_sangraha/main.dart';
import 'package:bhajan_sangraha/models/bhajan.dart';
import 'package:bhajan_sangraha/models/mandali.dart';
import 'package:bhajan_sangraha/screens/mandali_screen.dart';
import 'package:bhajan_sangraha/services/app_navigator.dart';
import 'package:bhajan_sangraha/services/bookmark_service.dart';
import 'package:bhajan_sangraha/services/deep_link_service.dart';
import 'package:bhajan_sangraha/services/hive_service.dart';
import 'package:bhajan_sangraha/services/mandali_service.dart';
import 'package:bhajan_sangraha/services/my_mandalis.dart';
import 'package:bhajan_sangraha/services/prefs_service.dart';
import 'package:bhajan_sangraha/services/sync_service.dart';
import 'package:bhajan_sangraha/widgets/bottom_nav.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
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
    await tester.tap(find.text('Join').last);
    await _until(tester, find.byType(MandaliScreen));
    // Twenty-five kirtans have been held. The next one still shows.
    await _until(tester, find.text('Sita ko ghar'));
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

    // Someone else joins, is made a representative, then is removed — and
    // is no longer one.
    await FirebaseAuth.instance.signOut();
    await FirebaseAuth.instance.signInAnonymously();
    final other = svc.uid!;
    await svc.join(id: id, name: 'Other');
    await _run(tester, 1500);
    await FirebaseAuth.instance.signInWithCredential(
      GoogleAuthProvider.credential(
        idToken:
            '{"sub":"rep","email":"rep@example.com","email_verified":true}',
      ),
    );
    expect(svc.uid, me);
    await svc.promoteToAdmin(id, other);
    expect((await svc.fetch(id))!.admins, unorderedEquals([me, other]));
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
    Future<void> elsewhere(String method, String id) async {
      final client = HttpClient();
      final request = await client.openUrl(
        method,
        Uri.parse(
          'http://$_host:8080/v1/projects/bhajan-sangraha-pahadilabs'
          '/databases/(default)/documents/users/$uid/bookmarks/$id',
        ),
      );
      request.headers.set('Authorization', 'Bearer owner');
      if (method == 'PATCH') {
        request.headers.contentType = ContentType.json;
        request.write('{"fields":{"bhajan_id":{"stringValue":"$id"}}}');
      }
      expect((await request.close()).statusCode, 200);
      client.close();
    }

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
}
