import 'dart:io';

import 'package:bhajan_sangraha/services/feedback_service.dart';
import 'package:bhajan_sangraha/services/hive_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// A correction typed into the suggest sheet is queued in Hive before any
/// network call, and only leaves the queue once Firestore has taken it.
/// These tests are about that queue: a report that silently disappears is
/// worse than a button that was never offered, because the reader believes
/// they have told us.
///
/// There is no Firebase app in the test harness, so the push always fails
/// here — which is exactly the offline case worth pinning.
void main() {
  late Directory tempDir;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    PackageInfo.setMockInitialValues(
      appName: 'Bhajan Sangraha',
      packageName: 'com.pahadilabs.bhajan_sangraha',
      version: '1.0.1',
      buildNumber: '17',
      buildSignature: '',
    );
    tempDir = Directory.systemTemp.createTempSync('feedback_queue_test');
    await HiveService.instance.init(testPath: tempDir.path);
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    tempDir.deleteSync(recursive: true);
  });

  List<Map<dynamic, dynamic>> queued() =>
      ((HiveService.instance.metaBox.get('feedback_pending') as List?) ?? [])
          .cast<Map>()
          .map((m) => Map<dynamic, dynamic>.from(m))
          .toList();

  test('a suggestion keeps what it was about', () async {
    await FeedbackService.instance.submit(
      'चरण ७ को मन्त्र मिलेन',
      topic: 'puja',
      subject: 'ganesh',
    );

    final pending = queued();
    expect(pending, hasLength(1));
    expect(pending.single['message'], 'चरण ७ को मन्त्र मिलेन');
    // Without these the report is unactionable — it could be any of the
    // four vidhis.
    expect(pending.single['topic'], 'puja');
    expect(pending.single['subject'], 'ganesh');
  });

  test('the general prompt sends no topic, and that is allowed', () async {
    await FeedbackService.instance.submit('राम्रो एप');

    final pending = queued();
    expect(pending, hasLength(1));
    expect(pending.single['topic'], isNull);
    expect(pending.single['subject'], isNull);
  });

  test('a failed push leaves the suggestion queued, not dropped', () async {
    await FeedbackService.instance.submit(
      'आरतीको दुई हरफ फरक छ',
      topic: 'puja',
      subject: 'satyanarayan',
    );
    // submit() kicks off a flush in the background; give it a turn to fail.
    await FeedbackService.instance.flushPending();

    expect(queued(), hasLength(1), reason: 'must survive a failed send');
  });

  test('entries queued by an older build still flush', () async {
    // What a build without topic/subject wrote. flushPending must not
    // assume the keys exist.
    await HiveService.instance.metaBox.put('feedback_pending', [
      {
        'message': 'पुरानो प्रतिक्रिया',
        'created_at': DateTime.now().millisecondsSinceEpoch,
        'uid': null,
      },
    ]);

    await expectLater(FeedbackService.instance.flushPending(), completes);
    expect(queued(), hasLength(1));
  });

  test('an empty suggestion is never queued', () async {
    await FeedbackService.instance.submit('   ');
    expect(queued(), isEmpty);
  });
}
