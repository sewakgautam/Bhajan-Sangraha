import 'dart:io';

import 'package:bhajan_sangraha/models/bhajan.dart';
import 'package:bhajan_sangraha/models/gita_quote.dart';
import 'package:bhajan_sangraha/services/bookmark_service.dart';
import 'package:bhajan_sangraha/services/hive_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

void main() {
  late Directory dir;
  final hive = HiveService.instance;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('sync_store_test');
    await hive.init(testPath: dir.path);
  });
  tearDown(() async {
    await Hive.deleteFromDisk();
    dir.deleteSync(recursive: true);
  });

  Bhajan bhajan(String id, int updatedAt) => Bhajan.fromFirestore(id, {
    'number': 1,
    'title_devanagari': id,
    'lyrics_devanagari': 'x',
    'category': 'ram',
    'updated_at': Timestamp.fromMillisecondsSinceEpoch(updatedAt),
  });

  test('a full download removes what has been unpublished', () async {
    await hive.upsertBhajans([bhajan('a', 1), bhajan('b', 2)]);
    await hive.replaceBhajans([bhajan('b', 2), bhajan('c', 3)]);
    expect(hive.bhajansById().keys, unorderedEquals(['b', 'c']));
  });

  test('an empty answer never empties the phone', () async {
    await hive.upsertBhajans([bhajan('a', 1)]);
    await hive.replaceBhajans(const []);
    expect(hive.bhajanCount, 1);
  });

  test('the next sync starts from the newest edit held', () async {
    expect(hive.newestBhajanAt, 0);
    await hive.upsertBhajans([bhajan('a', 500), bhajan('b', 900)]);
    expect(hive.newestBhajanAt, 900);
  });

  test('a removal waiting to be sent belongs to one account', () async {
    await hive.setPendingDeletes(['other:a', 'me:b', 'legacy']);
    // Fails for want of Firebase, so the removal is kept — for "me" only.
    await BookmarkService.instance.remove('c', uid: 'me');
    await pumpEventQueue();
    expect(
      hive.getPendingDeletes(),
      unorderedEquals(['other:a', 'me:b', 'me:c']),
    );
  });

  test('bookmarking again withdraws a removal not yet sent', () async {
    await hive.setPendingDeletes(['me:a', 'other:a']);
    await BookmarkService.instance.add('a', uid: 'me');
    expect(hive.getPendingDeletes(), ['other:a']);
  });

  group('the verse label', () {
    GitaQuote quote(String? ref) => GitaQuote.fromFirestore('q', {
      'text_devanagari': 'x',
      'chapter': 4,
      'verse': 7,
      'chapter_verse': ref,
    });

    test('covers every verse in a combined entry', () {
      expect(quote('अध्याय ४ - श्लोक ७-८').verseSpan, '7-8');
    });

    test('is the plain number otherwise', () {
      expect(quote('अध्याय ४ - श्लोक ७').verseSpan, '7');
      expect(quote(null).verseSpan, '7');
    });
  });
}
