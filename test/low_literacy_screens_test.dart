// The platform interfaces are only reachable through the plugins themselves,
// and faking them is what lets these screens be built without Firebase.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:io';

import 'package:bhajan_sangraha/l10n/app_localizations.dart';
import 'package:bhajan_sangraha/screens/mandali_create_screen.dart';
import 'package:bhajan_sangraha/screens/mandali_home_screen.dart';
import 'package:bhajan_sangraha/screens/mandali_scan_screen.dart';
import 'package:bhajan_sangraha/screens/settings_screen.dart';
import 'package:bhajan_sangraha/services/hive_service.dart';
import 'package:bhajan_sangraha/theme/app_theme.dart';
import 'package:bhajan_sangraha/widgets/big_choice.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class _User extends Fake
    with MockPlatformInterfaceMixin
    implements UserPlatform {
  @override
  String get uid => 'u';
  @override
  bool get isAnonymous => false;
  @override
  String? get displayName => 'सीता';
  @override
  String? get email => 'sita@example.com';
  @override
  String? get photoURL => null;
}

class _Auth extends FirebaseAuthPlatform with MockPlatformInterfaceMixin {
  UserPlatform? user;
  @override
  FirebaseAuthPlatform delegateFor({
    required FirebaseApp app,
    Persistence? persistence,
  }) => this;
  @override
  FirebaseAuthPlatform setInitialValues({
    dynamic currentUser,
    String? languageCode,
  }) => this;
  @override
  UserPlatform? get currentUser => user;
  @override
  set currentUser(UserPlatform? u) => user = u;
  @override
  Stream<UserPlatform?> userChanges() => const Stream.empty();
}

/// Opened by elderly people on small phones with the text turned up, so every
/// one of these has to fit there and be readable.
void main() {
  final auth = _Auth();
  const camera = 'dev.steenbakker.mobile_scanner/scanner';
  var cameraRefused = false;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    FirebaseAuthPlatform.instance = auth;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final events in ['event', 'deviceOrientation']) {
      messenger.setMockMethodCallHandler(
        MethodChannel('$camera/$events'),
        (_) async => null,
      );
    }
    messenger.setMockMethodCallHandler(
      const MethodChannel('$camera/method'),
      (call) => switch (call.method) {
        'state' => Future.value(cameraRefused ? 2 : 1),
        'request' => Future.value(!cameraRefused),
        // A camera that is opening, for as long as the test looks at it.
        'start' => Completer<Object?>().future,
        _ => Future.value(),
      },
    );
    final dir = Directory.systemTemp.createTempSync();
    await HiveService.instance.init(testPath: dir.path);
  });

  Future<void> open(
    WidgetTester t,
    Widget screen, {
    Locale locale = const Locale('en'),
    double scale = 1,
    Size size = const Size(360, 740),
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen,
      ),
    );
    await t.pump(const Duration(milliseconds: 400));
  }

  // First, because the scanner lets one camera open at a time and the tests
  // below leave theirs opening.
  testWidgets('a refused camera leads to the code by itself', (t) async {
    auth.user = null;
    cameraRefused = true;
    addTearDown(() => cameraRefused = false);
    await open(t, const MandaliScanScreen());
    await t.pumpAndSettle();
    expect(
      t.widget<ChoiceButtons<bool>>(find.byType(ChoiceButtons<bool>)).selected,
      isTrue,
    );
    expect(find.textContaining('The camera did not open'), findsOneWidget);
  });

  for (final locale in AppLocalizations.supportedLocales) {
    for (final scale in [1.0, 2.0]) {
      for (final (name, user, build) in [
        ('mandali', null, MandaliHomeScreen.new),
        ('join', null, MandaliScanScreen.new),
        ('make, signed out', null, MandaliCreateScreen.new),
        ('make', _User(), MandaliCreateScreen.new),
        ('more, signed out', null, SettingsScreen.new),
        ('more', _User(), SettingsScreen.new),
      ]) {
        testWidgets('$name fits a small phone, $locale at $scale', (t) async {
          auth.user = user;
          await open(
            t,
            build(),
            locale: locale,
            scale: scale,
            size: const Size(320, 640),
          );
          expect(t.takeException(), isNull);
          final list = find.byType(ListView);
          if (list.evaluate().isNotEmpty) {
            for (var i = 0; i < 8; i++) {
              await t.drag(list.first, const Offset(0, -500));
              await t.pump();
              expect(t.takeException(), isNull);
            }
          }
        });
      }
    }
  }

  testWidgets('making a mandali asks one thing at a time', (t) async {
    auth.user = _User();
    await open(t, const MandaliCreateScreen());

    // Nothing typed: it says so and stays.
    expect(find.text('What is your mandali called?'), findsOneWidget);
    await t.tap(find.text('Next'));
    await t.pump();
    expect(find.text('What is your mandali called?'), findsOneWidget);

    await t.enterText(find.byType(TextField), 'शिव मण्डली');
    await t.tap(find.text('Next'));
    await t.pump();
    expect(find.text('What is your name?'), findsOneWidget);
    expect(find.text('सीता'), findsOneWidget);

    await t.tap(find.text('Next'));
    await t.pump();
    expect(find.byType(TextField), findsNothing);

    // The phone's own back button goes to the question before.
    await t.binding.handlePopRoute();
    await t.pump();
    expect(find.text('What is your name?'), findsOneWidget);
    await t.tap(find.text('Go back'));
    await t.pump();
    expect(find.text('शिव मण्डली'), findsOneWidget);
  });

  testWidgets('a code is typed one letter to a box', (t) async {
    auth.user = null;
    await open(t, const MandaliScanScreen());
    await t.tap(find.text('Type code'));
    await t.pump();
    await t.enterText(find.byType(TextField), 'ab-3');
    await t.pump();
    for (final letter in ['A', 'B', '3']) {
      expect(find.text(letter), findsOneWidget);
    }
  });

  testWidgets('signing out is offered only to somebody signed in', (t) async {
    const tall = Size(360, 2400);
    auth.user = null;
    await open(t, const SettingsScreen(), size: tall);
    expect(find.text('Sign out'), findsNothing);
    expect(find.byType(ChoiceButtons<ThemeMode>), findsOneWidget);
  });

  // Not a check: draws the screens for a person to look at.
  final shots = Platform.environment['SHOTS'];
  testWidgets('screenshots', skip: shots == null, (t) async {
    await t.runAsync(() async {
      Future<void> font(String family, String path) async {
        final bytes = File(path).readAsBytesSync();
        await (FontLoader(
          family,
        )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
      }

      for (final (weight, file) in [
        ('regular', 'Regular'),
        ('500', 'Medium'),
        ('600', 'SemiBold'),
        ('700', 'Bold'),
      ]) {
        final f = 'assets/google_fonts/Poppins-$file.ttf';
        await font(
          'Poppins_$weight',
          File(f).existsSync() ? f : 'assets/google_fonts/Poppins-Medium.ttf',
        );
      }
      await font(
        'MaterialIcons',
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
            'material_fonts/MaterialIcons-Regular.otf',
      );
    });
    Future<void> shoot(String name) => expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$shots/$name.png'),
    );
    const ne = Locale('ne');
    auth.user = null;
    await open(t, const MandaliHomeScreen(), locale: ne);
    await shoot('m1-home');
    await open(t, const MandaliScanScreen(), locale: ne);
    await shoot('m2-scan');
    await t.tap(find.text('कोड लेख्ने'));
    await t.pump(const Duration(seconds: 1));
    await t.enterText(find.byType(TextField), 'K7');
    await t.pump();
    await shoot('m3-code');
    auth.user = _User();
    await open(t, const MandaliCreateScreen(), locale: ne);
    await t.enterText(find.byType(TextField), 'शिव भजन मण्डली');
    await t.pump();
    await shoot('m4-create1');
    await t.tap(find.text('अर्को'));
    await t.pump();
    await t.tap(find.text('अर्को'));
    await t.pump(const Duration(seconds: 5));
    await shoot('m5-create3');
    auth.user = null;
    await open(
      t,
      const SettingsScreen(),
      locale: ne,
      size: const Size(360, 1500),
    );
    await shoot('m6-more');
  });
}
