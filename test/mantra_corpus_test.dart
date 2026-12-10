import 'dart:convert';
import 'dart:io';

import 'package:bhajan_sangraha/models/mantra.dart';
import 'package:flutter_test/flutter_test.dart';

/// Parsed against the REAL corpus, not a fixture — same reasoning as
/// puja_content_test.dart. These twelve mantras are the whole module; a
/// field dropped in the JSON is not a compile error, it is a blank row.
List<Map<String, dynamic>> loadCorpus() {
  final file = File('../tools/import/mantras.json');
  final raw = jsonDecode(file.readAsStringSync()) as List;
  return raw.cast<Map<String, dynamic>>();
}

/// Exactly the document tools/import/upload_mantras.py writes.
Mantra mantraFrom(Map<String, dynamic> rec) => Mantra(
  id: rec['id'] as String,
  order: rec['order'] as int,
  deity: rec['deity'] as String,
  deityDevanagari: rec['deity_devanagari'] as String,
  titleDevanagari: rec['title_devanagari'] as String,
  titleRoman: rec['title_roman'] as String,
  textDevanagari: rec['text_devanagari'] as String,
  textRoman: rec['text_roman'] as String,
  meaningDevanagari: rec['meaning_devanagari'] as String,
  japCount: rec['jap_count'] as int,
  bestTime: rec['best_time'] as String,
  benefit: rec['benefit'] as String,
  updatedAt: 0,
  youtubeUrl: (rec['youtube_url'] as String?) ?? '',
);

void main() {
  final corpus = loadCorpus();

  test('the corpus holds all twelve mantras, in order', () {
    expect(corpus.length, 12);
    expect(corpus.map((r) => r['order']), [
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
    ]);
  });

  /// Every record carries the key even where it is empty, so that a link
  /// pasted into the OneLabs admin has a matching slot in the corpus to be
  /// copied back into. A record missing it entirely is how a link gets
  /// lost in the next rebuild.
  test('every record carries a youtube_url slot', () {
    for (final rec in corpus) {
      expect(
        rec.containsKey('youtube_url'),
        isTrue,
        reason: '${rec['id']} has no youtube_url key',
      );
      expect(rec['youtube_url'], isA<String>());
    }
  });

  /// A link the player cannot read an id out of shows no card and raises
  /// nothing — indistinguishable from a mantra with no recording. The
  /// uploader rejects one; this catches a hand-edit afterwards.
  test('any recitation link that is set is one the player can read', () {
    final youtube = RegExp(
      r'^https://(?:www\.|m\.|music\.)?'
      r'(?:youtube\.com/(?:watch\?(?:.*&)?v=|embed/|shorts/|live/)'
      r'|youtu\.be/)[A-Za-z0-9_-]{11}(?:[?&#].*)?$',
    );
    for (final rec in corpus) {
      final url = (rec['youtube_url'] as String?) ?? '';
      if (url.isEmpty) continue;
      expect(
        youtube.hasMatch(url),
        isTrue,
        reason:
            '${rec['id']}: $url is not a link the app can read an id '
            'from, so the mantra would silently show no video',
      );
    }
  });

  test('ids are unique', () {
    final ids = corpus.map((r) => r['id']).toList();
    expect(ids.toSet().length, ids.length);
  });

  /// The list screen draws a group header whenever `deity` differs from the
  /// row before it. A deity appearing in two separate runs of the ordering
  /// would therefore be given two headers, with the same name, which reads
  /// as two different groups. Both the builder and the uploader check this;
  /// so does this test, because the JSON can be hand-edited after both.
  test('each deity occupies one contiguous run of the ordering', () {
    final seen = <String>{};
    String? prev;
    for (final rec in corpus) {
      final deity = rec['deity'] as String;
      if (deity != prev) {
        expect(
          seen.contains(deity),
          isFalse,
          reason: '$deity is split across two runs of order',
        );
        seen.add(deity);
        prev = deity;
      }
    }
  });

  test('a deity has exactly one display name', () {
    final names = <String, Set<String>>{};
    for (final rec in corpus) {
      names
          .putIfAbsent(rec['deity'] as String, () => <String>{})
          .add(rec['deity_devanagari'] as String);
    }
    for (final entry in names.entries) {
      expect(entry.value, hasLength(1), reason: entry.key);
    }
  });

  group('every mantra', () {
    for (final rec in corpus) {
      final m = mantraFrom(rec);

      test('${m.id}: has everything a row and a page need', () {
        expect(m.deity, isNotEmpty);
        expect(m.deityDevanagari, isNotEmpty);
        expect(m.titleDevanagari, isNotEmpty);
        expect(m.titleRoman, isNotEmpty);
        expect(m.textDevanagari.trim(), isNotEmpty);
        expect(m.textRoman.trim(), isNotEmpty);
        // The meaning is the reason these were worth splitting out of
        // bhajan-066 at all: a mantra in Sanskrit that a reader cannot
        // read is not content, it is decoration.
        expect(m.meaningDevanagari.trim(), isNotEmpty);
        expect(m.bestTime, isNotEmpty);
        expect(m.benefit, isNotEmpty);
        expect(m.japCount, greaterThan(0));
        expect(m.order, greaterThan(0));
      });

      test('${m.id}: the Devanagari really is Devanagari', () {
        // Catches a record where the roman and Devanagari fields were
        // filled in the wrong order — which produces a page that looks
        // populated and is entirely wrong.
        expect(
          RegExp(r'[ऀ-ॿ]').hasMatch(m.textDevanagari),
          isTrue,
          reason: m.id,
        );
        expect(
          RegExp(r'[ऀ-ॿ]').hasMatch(m.textRoman),
          isFalse,
          reason: '${m.id}: text_roman holds Devanagari',
        );
      });
    }
  });

  test('every mantra that was in bhajan-066 is still here', () {
    // The twelve titles as the combined bhajan listed them. This is the
    // migration's receipt: these mantras were split out of one bhajan, and
    // losing one in the process would be invisible otherwise.
    const titles = [
      'गणेश मूल मन्त्र',
      'गणेश ध्यान श्लोक',
      'शिव पञ्चाक्षरी मन्त्र',
      'महामृत्युञ्जय मन्त्र',
      'हनुमान मूल मन्त्र',
      'हनुमान ध्यान मन्त्र',
      'नवार्ण मन्त्र',
      'मङ्गल मन्त्र',
      'सूर्य मूल मन्त्र',
      'गायत्री मन्त्र',
      'विष्णु मन्त्र',
      'विष्णु ध्यान श्लोक',
    ];
    final present = corpus.map((r) => r['title_devanagari']).toSet();
    for (final title in titles) {
      expect(present, contains(title), reason: title);
    }
  });

  group('a malformed document does not take down the list', () {
    test('missing fields read as empty rather than throwing', () {
      final m = Mantra.fromFirestore('x', {});
      expect(m.id, 'x');
      expect(m.order, 0);
      expect(m.titleDevanagari, isEmpty);
      expect(m.textDevanagari, isEmpty);
      expect(m.japCount, 0);
      expect(m.hasJapCount, isFalse);
      expect(m.hasPractice, isFalse);
    });

    test('wrongly typed fields fall back instead of crashing', () {
      final m = Mantra.fromFirestore('x', {
        'order': 'not an int',
        'jap_count': 'not an int',
        'title_devanagari': 42,
        'deity': null,
      });
      expect(m.order, 0);
      expect(m.japCount, 0);
      expect(m.deity, isEmpty);
      // Stringified, not dropped. A number typed into the title box should
      // be visibly wrong — which gets it reported and fixed — rather than
      // leaving a row that looks deliberately blank.
      expect(m.titleDevanagari, '42');
    });

    test('an integer arriving as a string is still read', () {
      // Firestore REST writes integers as strings; so does a human typing
      // into a form.
      final m = Mantra.fromFirestore('x', {'order': '3', 'jap_count': '108'});
      expect(m.order, 3);
      expect(m.japCount, 108);
      expect(m.hasJapCount, isTrue);
    });

    test('surrounding whitespace is trimmed off', () {
      final m = Mantra.fromFirestore('x', {
        'title_devanagari': '  गायत्री मन्त्र  ',
        'best_time': '   ',
      });
      expect(m.titleDevanagari, 'गायत्री मन्त्र');
      expect(m.bestTime, isEmpty);
    });

    /// Added to the model after the corpus had already shipped, so a
    /// document written before it existed has no `youtube_url` at all —
    /// and most documents that do have one have it empty. Neither may
    /// throw, and neither may produce a video card.
    test('a mantra with no recitation link has no video', () {
      expect(Mantra.fromFirestore('x', {}).youtubeUrl, isEmpty);
      expect(Mantra.fromFirestore('x', {}).hasVideo, isFalse);
      expect(
        Mantra.fromFirestore('x', {'youtube_url': '   '}).hasVideo,
        isFalse,
      );
    });

    test('a recitation link is carried through, trimmed', () {
      final m = Mantra.fromFirestore('x', {
        'youtube_url': '  https://youtu.be/dQw4w9WgXcQ  ',
      });
      expect(m.youtubeUrl, 'https://youtu.be/dQw4w9WgXcQ');
      expect(m.hasVideo, isTrue);
    });

    test('hasPractice is true on any one of the three facts alone', () {
      expect(Mantra.fromFirestore('x', {'jap_count': 108}).hasPractice, isTrue);
      expect(
        Mantra.fromFirestore('x', {'best_time': 'बिहान'}).hasPractice,
        isTrue,
      );
      expect(
        Mantra.fromFirestore('x', {'benefit': 'शान्ति'}).hasPractice,
        isTrue,
      );
    });
  });
}
