import 'dart:io';

import 'package:bhajan_sangraha/models/bhajan.dart';
import 'package:bhajan_sangraha/models/category.dart';
import 'package:bhajan_sangraha/services/hive_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

/// The derived views HiveService hands out are cached, and a cache that
/// outlives the data it came from shows the user stale bhajans. These tests
/// are about that, not about speed.
void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('hive_cache_test');
    await HiveService.instance.init(testPath: tempDir.path);
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    tempDir.deleteSync(recursive: true);
  });

  // The default category must not be 'shlok': HiveService.upsertBhajans
  // refuses those, because during the migration window the server serves
  // the same documents from both collections. These tests are about the
  // derived caches, not about the split, so any real category will do.
  Bhajan bhajan(int number, {String category = 'ganesh', String? id}) => Bhajan(
    id: id ?? 'bhajan-${number.toString().padLeft(3, '0')}',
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

  final hive = HiveService.instance;

  test('bhajansByNumber sorts by number, whatever order they arrived', () async {
    await hive.upsertBhajans([bhajan(30), bhajan(2), bhajan(11)]);
    expect(hive.bhajansByNumber().map((b) => b.number), [2, 11, 30]);
  });

  test('the sorted list is reused until the corpus changes', () async {
    await hive.upsertBhajans([bhajan(1), bhajan(2)]);
    final first = hive.bhajansByNumber();
    expect(identical(hive.bhajansByNumber(), first), isTrue,
        reason: 'repeat reads should not rebuild the list');

    await hive.upsertBhajans([bhajan(3)]);
    final second = hive.bhajansByNumber();
    expect(identical(second, first), isFalse,
        reason: 'a write must invalidate the cache');
    expect(second.map((b) => b.number), [1, 2, 3]);
  });

  test('an edit that keeps the count still invalidates', () async {
    await hive.upsertBhajans([bhajan(1), bhajan(2)]);
    final before = hive.bhajansByNumber();
    // Same id, same count, different content. The home screen compares the
    // list by identity precisely so this case is not missed.
    await hive.upsertBhajans([
      Bhajan(
        id: 'bhajan-001',
        number: 1,
        titleDevanagari: 'नयाँ',
        titleRoman: 'New',
        lyricsDevanagari: 'x',
        lyricsRoman: 'x',
        category: 'ganesh',
        keywords: const [],
        firstLineDevanagari: 'x',
        firstLineRoman: 'x',
        updatedAt: 1,
      ),
    ]);
    final after = hive.bhajansByNumber();
    expect(identical(after, before), isFalse);
    expect(after.length, 2);
    expect(after.first.titleRoman, 'New');
  });

  test('the sorted list cannot be reordered by a caller', () async {
    await hive.upsertBhajans([bhajan(1), bhajan(2)]);
    // Callers used to write `getAllBhajans()..sort(...)`; doing that to a
    // cached list would reorder it for every other screen.
    expect(
      () => hive.bhajansByNumber().sort((a, b) => b.number.compareTo(a.number)),
      throwsUnsupportedError,
    );
  });

  test('bhajansById finds each one and follows updates', () async {
    await hive.upsertBhajans([bhajan(1), bhajan(2)]);
    expect(hive.bhajansById()['bhajan-001']!.number, 1);
    expect(hive.bhajansById()['nope'], isNull);

    await hive.upsertBhajans([bhajan(9, id: 'bhajan-009')]);
    expect(hive.bhajansById()['bhajan-009'], isNotNull);
  });

  test('categories sort by sortOrder and are keyed by id', () async {
    await hive.setCategories([
      Category(
        id: 'shlok',
        nameDevanagari: 'श्लोक',
        nameEnglish: 'Shlok',
        sortOrder: 12,
      ),
      Category(
        id: 'krishna',
        nameDevanagari: 'कृष्ण',
        nameEnglish: 'Krishna',
        sortOrder: 1,
      ),
    ]);
    expect(hive.categoriesSorted().map((c) => c.id), ['krishna', 'shlok']);
    expect(hive.categoriesById()['shlok']!.nameDevanagari, 'श्लोक');
  });

  test('the category caches are reused, then invalidated on write', () async {
    await hive.setCategories([
      Category(
        id: 'a',
        nameDevanagari: 'क',
        nameEnglish: 'A',
        sortOrder: 1,
      ),
    ]);
    final sorted = hive.categoriesSorted();
    final byId = hive.categoriesById();
    expect(identical(hive.categoriesSorted(), sorted), isTrue);
    expect(identical(hive.categoriesById(), byId), isTrue);

    await hive.setCategories([
      Category(
        id: 'a',
        nameDevanagari: 'क',
        nameEnglish: 'A',
        sortOrder: 1,
      ),
      Category(
        id: 'b',
        nameDevanagari: 'ख',
        nameEnglish: 'B',
        sortOrder: 2,
      ),
    ]);
    expect(identical(hive.categoriesSorted(), sorted), isFalse);
    expect(hive.categoriesSorted(), hasLength(2));
    expect(hive.categoriesById()['b'], isNotNull);
  });

  test('empty boxes give empty views rather than throwing', () {
    expect(hive.bhajansByNumber(), isEmpty);
    expect(hive.bhajansById(), isEmpty);
    expect(hive.categoriesSorted(), isEmpty);
    expect(hive.categoriesById(), isEmpty);
  });

  test('getAllBhajans still returns a list the caller may sort', () async {
    await hive.upsertBhajans([bhajan(2), bhajan(1)]);
    // Left mutable on purpose: it is the uncached escape hatch.
    final list = hive.getAllBhajans()
      ..sort((a, b) => a.number.compareTo(b.number));
    expect(list.map((b) => b.number), [1, 2]);
  });
}
