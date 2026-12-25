import 'dart:io';

import 'package:bhajan_sangraha/models/bhajan.dart';
import 'package:bhajan_sangraha/models/bookmark.dart';
import 'package:bhajan_sangraha/models/gita_quote.dart';
import 'package:bhajan_sangraha/models/mandali.dart';
import 'package:bhajan_sangraha/models/mantra.dart';
import 'package:bhajan_sangraha/models/puja.dart';
import 'package:bhajan_sangraha/screens/library_item.dart';
import 'package:bhajan_sangraha/screens/search_screen.dart';
import 'package:bhajan_sangraha/services/account_deletion.dart';
import 'package:bhajan_sangraha/services/bookmark_service.dart';
import 'package:bhajan_sangraha/services/hive_service.dart';
import 'package:bhajan_sangraha/services/my_mandalis.dart';
import 'package:bhajan_sangraha/services/notification_taps.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

GitaQuote _verse(String id, int chapter, int verse, String text, {String? at}) =>
    GitaQuote.fromFirestore(id, {
      'number': chapter * 100 + verse,
      'chapter': chapter,
      'verse': verse,
      'text_devanagari': text,
      'chapter_verse': at ?? 'अध्याय $chapter - श्लोक $verse',
    });

void main() {
  late Directory dir;
  final hive = HiveService.instance;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('library_test');
    await hive.init(testPath: dir.path);
    await hive.upsertBhajans([
      Bhajan.fromFirestore('gayatri', {
        'title_devanagari': 'गायत्री भजन',
        'title_roman': 'Gayatri Bhajan',
        'lyrics_devanagari': 'x',
      }),
    ]);
    await hive.setMantras([
      Mantra.fromFirestore('gayatri', {
        'title_devanagari': 'गायत्री मन्त्र',
        'title_roman': 'Gayatri Mantra',
      }),
    ]);
    await hive.setPujas([
      Puja.fromFirestore('ganesh', {'name_devanagari': 'श्री गणेश पूजा'}),
    ]);
    await hive.setGitaQuotes([
      _verse('g247', 2, 47, 'कर्मण्येवाधिकारस्ते'),
      _verse('g1247', 12, 47, 'अन्य'),
      _verse('g47', 4, 7, 'यदा यदा हि धर्मस्य', at: 'अध्याय ४ - श्लोक ७-८'),
    ]);
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    dir.deleteSync(recursive: true);
  });

  test('search reaches every kind of text', () {
    final search = LibrarySearch();
    List<String> keys(String q) => [for (final i in search.find(q)) i.key];
    expect(keys('GAYATRI'), ['gayatri', 'mantra:gayatri']);
    expect(keys('गणेश'), ['puja:ganesh']);
    expect(keys('कर्मण्ये'), ['gita:g247']);
    for (final q in ['2.47', '२.४७', '2:47', ' २ ४७ ']) {
      expect(keys(q), ['gita:g247'], reason: q);
    }
    expect(keys('4.8'), ['gita:g47'], reason: 'the second verse of a span');
    expect(keys('9.99'), isEmpty);
    expect(keys('  '), isEmpty);
  });

  test('the same id in two collections is two bookmarks', () async {
    final service = BookmarkService.instance;
    await hive.bookmarksBox.put(
      'me:${BookmarkService.mantraKey('gayatri')}',
      Bookmark(bhajanId: 'mantra:gayatri', bookmarkedAt: 1),
    );
    expect(service.isBookmarked('gayatri', uid: 'me'), isFalse);
    expect(service.isBookmarked('mantra:gayatri', uid: 'me'), isTrue);
    expect(
      otherItemsByKey().keys,
      containsAll(['mantra:gayatri', 'puja:ganesh', 'gita:g247']),
    );
    // Removed offline: the kind survives the list of removals still to send.
    await hive.setPendingDeletes(['me:mantra:gayatri']);
    await service.applyRemote(
      'me',
      known: const [],
      remoteIds: {'mantra:gayatri', 'puja:ganesh'},
    );
    expect(service.isBookmarked('puja:ganesh', uid: 'me'), isTrue);
  });

  test('a deleted account leaves this phone, and nobody else does', () async {
    for (final uid in ['me', 'you']) {
      await hive.bookmarksBox.put(
        '$uid:a',
        Bookmark(bhajanId: 'a', bookmarkedAt: 1),
      );
    }
    await hive.setPendingDeletes(['me:b', 'you:b']);
    MyMandalis.instance
      ..uidProvider = (() => 'me')
      ..writeAccountList = ((_, _) async {});
    await MyMandalis.instance.add('ABCD');

    await AccountDeletion.instance.forgetOnThisPhone('me', ['ABCD']);
    expect(hive.bookmarksBox.keys, ['you:a']);
    expect(hive.getPendingDeletes(), ['you:b']);
    expect(MyMandalis.instance.ids, isEmpty);
  });

  test('a kirtan is at the house as it is called now', () {
    MandaliSession at(String? host, {bool mandir = false}) => MandaliSession(
      id: 's',
      scheduledAt: DateTime(2027),
      venueLabel: 'Raam को घरमा',
      status: SessionStatus.upcoming,
      isMandir: mandir,
      hostUid: host,
    );
    const ram = MandaliMember(
      uid: 'ram',
      name: 'Ram',
      position: 1,
      isAdmin: false,
    );
    expect(at('ram').namedFrom([ram]).venueLabel, 'Ram को घरमा');
    expect(at('gone').namedFrom([ram]).venueLabel, 'Raam को घरमा');
    expect(at(null, mandir: true).namedFrom([ram]).venueLabel, 'Raam को घरमा');
    expect(at('ram').namedFrom(null).venueLabel, 'Raam को घरमा');
  });

  test('what a notification opens', () {
    expect(NotificationTaps.gitaIdOf(NotificationTaps.gita('g-1')), 'g-1');
    expect(NotificationTaps.mandaliIdOf(NotificationTaps.gita('g-1')), isNull);
    expect(NotificationTaps.mandaliIdOf(NotificationTaps.mandali('AB')), 'AB');
    expect(NotificationTaps.gitaIdOf('gita:'), isNull);
  });
}
