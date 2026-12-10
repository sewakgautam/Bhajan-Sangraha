import 'dart:io';

import 'package:bhajan_sangraha/models/bhajan.dart';
import 'package:bhajan_sangraha/models/shlok.dart';
import 'package:bhajan_sangraha/services/hive_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

/// The shlok split: 345 Sanskrit stotra moved out of the `bhajans`
/// collection into `shloks`.
///
/// What is worth testing about it is not that two boxes exist, but the two
/// things that go wrong quietly:
///
///  * a phone upgrading across the split keeps its cached copies of the
///    shlok in the bhajan box, because an incremental sync only ever adds
///    and updates — so the bhajan corpus stays polluted for good and
///    "आजको भजन" can still offer a stotra to sing;
///  * a bookmark saved on a shlok before the split is stored under a bare
///    document id with no record of which collection it came from.
void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('shlok_split_test');
    await HiveService.instance.init(testPath: tempDir.path);
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    tempDir.deleteSync(recursive: true);
  });

  final hive = HiveService.instance;

  /// Writes straight to the bhajan box, bypassing
  /// [HiveService.upsertBhajans] and its shlok filter.
  ///
  /// This is what the purge exists to clean up: documents put there by an
  /// app build from BEFORE the split, which had no filter because there was
  /// no other collection for them to belong to. Going through
  /// upsertBhajans here would test nothing, since it now refuses them.
  Future<void> seedAsOldBuild(List<Bhajan> bhajans) async {
    final box = Hive.box<Bhajan>(HiveService.bhajansBoxName);
    await box.putAll({for (final b in bhajans) b.id: b});
    // Writing behind the service leaves its derived views cached. A real
    // pre-split build wrote to disk and the app then started fresh, so
    // drop them: an empty upsert invalidates without writing anything.
    await hive.upsertBhajans(const []);
  }

  Bhajan bhajan(int number, {required String category}) => Bhajan(
    id: 'bhajan-${number.toString().padLeft(3, '0')}',
    number: number,
    titleDevanagari: 'शीर्षक $number',
    titleRoman: 'Title $number',
    lyricsDevanagari: 'बोल',
    lyricsRoman: 'Bol',
    category: category,
    keywords: const ['k'],
    firstLineDevanagari: 'पहिलो',
    firstLineRoman: 'Pahilo',
    updatedAt: 0,
  );

  Shlok shlok(int number, {required String deity, String? title}) => Shlok(
    id: 'bhajan-${number.toString().padLeft(3, '0')}',
    number: number,
    titleDevanagari: title ?? 'शीर्षक $number',
    titleRoman: 'Title $number',
    textDevanagari: 'श्लोक',
    textRoman: 'Shlok',
    deity: deity,
    genre: 'stotram',
    keywords: const ['k'],
    firstLineDevanagari: 'पहिलो',
    firstLineRoman: 'Pahilo',
    updatedAt: 0,
  );

  group('the local purge', () {
    test('drops cached shlok out of the bhajan box, keeping the bhajans',
        () async {
      await seedAsOldBuild([
        bhajan(1, category: 'ganesh'),
        bhajan(2, category: 'shlok'),
        bhajan(3, category: 'krishna'),
        bhajan(4, category: 'shlok'),
      ]);
      expect(hive.bhajansByNumber().length, 4);

      await hive.purgeMigratedShloksIfNeeded();

      expect(
        hive.bhajansByNumber().map((b) => b.category),
        ['ganesh', 'krishna'],
        reason: 'only the shlok-category documents should have gone',
      );
    });

    test('invalidates the derived view, so nothing serves the stale list',
        () async {
      await seedAsOldBuild([
        bhajan(1, category: 'ganesh'),
        bhajan(2, category: 'shlok'),
      ]);
      final before = hive.bhajansByNumber();
      expect(before.length, 2);

      await hive.purgeMigratedShloksIfNeeded();

      expect(identical(hive.bhajansByNumber(), before), isFalse);
      expect(hive.bhajansByNumber().length, 1);
    });

    test('runs once, so a shlok re-added later is left alone', () async {
      await seedAsOldBuild([bhajan(2, category: 'shlok')]);
      await hive.purgeMigratedShloksIfNeeded();
      expect(hive.bhajansByNumber(), isEmpty);

      // Whatever put this here, it is not the migration's business any
      // more: a second pass that kept deleting would be an open-ended rule
      // about the corpus rather than a one-off repair. Nothing reaching the
      // box through upsertBhajans can be a shlok anyway.
      await seedAsOldBuild([bhajan(5, category: 'shlok')]);
      await hive.purgeMigratedShloksIfNeeded();
      expect(hive.bhajansByNumber().length, 1);
    });

    test('a fresh install has nothing to do and still records itself',
        () async {
      await hive.purgeMigratedShloksIfNeeded();
      await seedAsOldBuild([bhajan(2, category: 'shlok')]);
      await hive.purgeMigratedShloksIfNeeded();
      expect(hive.bhajansByNumber().length, 1,
          reason: 'the flag should already have been set by the first call');
    });
  });

  // The window between the migration's copy and delete phases, when the
  // server serves the same 345 texts from both collections.
  group('during the overlap window', () {
    test('a shlok offered as a bhajan is not stored as one', () async {
      await hive.upsertBhajans([
        bhajan(1, category: 'ganesh'),
        bhajan(2, category: 'shlok'),
        bhajan(3, category: 'krishna'),
      ]);
      expect(hive.bhajansByNumber().map((b) => b.number), [1, 3]);
    });

    test('a fresh install mid-window gets a clean bhajan library', () async {
      // The order a real first run happens in: the one-shot purge sees an
      // empty box and records itself, and only then does the sync arrive.
      // This is the case purgeMigratedShloksIfNeeded cannot catch.
      await hive.purgeMigratedShloksIfNeeded();
      await hive.upsertBhajans([
        bhajan(1, category: 'ganesh'),
        for (var n = 79; n < 90; n++) bhajan(n, category: 'shlok'),
      ]);
      await hive.upsertShloks([shlok(79, deity: 'shiv')]);

      expect(hive.bhajansByNumber().map((b) => b.number), [1],
          reason: 'the shlok must not land in the bhajan library');
      expect(hive.hasShloks, isTrue);
    });

    test('a page that is all shlok still invalidates the cache', () async {
      await hive.upsertBhajans([bhajan(1, category: 'ganesh')]);
      final before = hive.bhajansByNumber();
      await hive.upsertBhajans([bhajan(2, category: 'shlok')]);
      expect(identical(hive.bhajansByNumber(), before), isFalse,
          reason: 'callers treat a write as "the corpus may have changed"');
      expect(hive.bhajansByNumber().length, 1);
    });
  });

  group('the shlok views', () {
    test('group each deity into one run, alphabetical within it', () async {
      await hive.upsertShloks([
        shlok(3, deity: 'shiv', title: 'ख'),
        shlok(1, deity: 'ganesh', title: 'ग'),
        shlok(2, deity: 'shiv', title: 'क'),
        shlok(4, deity: 'devi', title: 'घ'),
      ]);

      final ordered = hive.shloksByDeity();
      expect(ordered.map((s) => s.deity), [
        'devi',
        'ganesh',
        'shiv',
        'shiv',
      ]);
      expect(
        ordered.where((s) => s.deity == 'shiv').map((s) => s.titleDevanagari),
        ['क', 'ख'],
      );
    });

    test('are cached until a write, like the bhajan views', () async {
      await hive.upsertShloks([shlok(1, deity: 'shiv')]);
      final first = hive.shloksByDeity();
      expect(identical(hive.shloksByDeity(), first), isTrue);

      await hive.upsertShloks([shlok(2, deity: 'devi')]);
      expect(identical(hive.shloksByDeity(), first), isFalse);
      expect(hive.shloksByDeity().length, 2);
    });

    test('shloksById keys every shlok, for bookmark resolution', () async {
      await hive.upsertShloks([shlok(7, deity: 'ram')]);
      expect(hive.shloksById()['bhajan-007']?.deity, 'ram');
    });

    test('an empty box gives empty views rather than throwing', () {
      expect(hive.shloksByDeity(), isEmpty);
      expect(hive.shloksById(), isEmpty);
      expect(hive.hasShloks, isFalse);
    });
  });

  group('reading a shlok from Firestore', () {
    test('accepts the lyrics_* field names the migration copies across', () {
      final s = Shlok.fromFirestore('bhajan-100', {
        'number': 100,
        'title_devanagari': 'लिङ्गाष्टकम्',
        'lyrics_devanagari': 'ब्रह्ममुरारि',
        'lyrics_roman': 'Brahmamurari',
        'deity': 'shiv',
      });
      expect(s.bodyDevanagari, 'ब्रह्ममुरारि');
      expect(s.bodyRoman, 'Brahmamurari');
      expect(s.lang, 'sa', reason: 'the corpus default');
    });

    test('prefers text_* where a document has been re-keyed', () {
      final s = Shlok.fromFirestore('bhajan-100', {
        'text_devanagari': 'नयाँ',
        'lyrics_devanagari': 'पुरानो',
      });
      expect(s.bodyDevanagari, 'नयाँ');
    });

    test('a number typed as a string still reads as one', () {
      // Firestore's REST API represents an integer as a string, and the
      // admin's form fields hand back whatever was typed.
      expect(Shlok.fromFirestore('x', {'number': '42'}).number, 42);
      expect(Shlok.fromFirestore('x', {'source_page': '7'}).sourcePage, 7);
    });

    test('a missing field falls back instead of throwing', () {
      // The whole-page risk: a cast that throws here takes out the entire
      // snapshot, so the list comes back empty rather than one shlok short.
      final s = Shlok.fromFirestore('bhajan-001', const {});
      expect(s.number, 0);
      expect(s.titleDevanagari, '');
      expect(s.bodyDevanagari, '');
      expect(s.meaningDevanagari, isNull);
      expect(s.keywords, isEmpty);
    });

    test('empty provenance strings read as absent, not as blank rows', () {
      final s = Shlok.fromFirestore('x', {'source_author': '  '});
      expect(s.sourceAuthor, isNull);
    });
  });
}
