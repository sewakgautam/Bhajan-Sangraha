import 'dart:convert';
import 'dart:io';

import 'package:bhajan_sangraha/models/puja.dart';
import 'package:flutter_test/flutter_test.dart';

/// Parsed against the REAL corpus, not a fixture.
///
/// The vidhi travels as a JSON string, which means a typo in it is not a
/// compile error — it is an empty page in front of somebody mid-puja. These
/// tests are the only thing standing between the two.
List<Map<String, dynamic>> loadCorpus() {
  final file = File('../tools/import/pujas.json');
  final raw = jsonDecode(file.readAsStringSync()) as List;
  return raw.cast<Map<String, dynamic>>();
}

Puja pujaFrom(Map<String, dynamic> rec) => Puja(
  id: rec['id'] as String,
  order: rec['order'] as int,
  nameDevanagari: rec['name_devanagari'] as String,
  subtitleDevanagari: rec['subtitle_devanagari'] as String,
  icon: rec['icon'] as String,
  // Exactly what tools/import/upload_pujas.py puts in content_json.
  contentJson: jsonEncode({
    for (final k in [
      'purpose',
      'best_time',
      'materials',
      'preparation',
      'sections',
      'mantras',
      'aarti',
      'katha',
      'closing',
    ])
      if (rec.containsKey(k)) k: rec[k],
  }),
  updatedAt: 0,
);

void main() {
  final corpus = loadCorpus();

  test('the corpus has every puja, in order', () {
    expect(corpus.length, 7);
    // The three daily vidhi lead; the occasional deity pujas follow. The
    // order is asserted rather than merely sorted so that reordering the
    // module is a deliberate edit to this list, not a side effect.
    expect(corpus.map((r) => r['id']), [
      'nitya',
      'pratah',
      'panchayatan',
      'ganesh',
      'satyanarayan',
      'lakshmi',
      'shiva',
    ]);
    expect(corpus.map((r) => r['order']), [1, 2, 3, 4, 5, 6, 7]);
  });

  group('every puja', () {
    for (final rec in corpus) {
      final puja = pujaFrom(rec);
      final c = puja.content;

      test('${puja.id}: parses into a usable vidhi', () {
        expect(c.purpose, isNotEmpty);
        expect(c.bestTime, isNotEmpty);
        expect(c.materials, isNotEmpty);
        expect(c.preparation, isNotEmpty);
        expect(c.sections, isNotEmpty);
        expect(c.mantras, isNotEmpty);
        expect(c.closing, isNotNull);
        expect(c.stepCount, greaterThan(5));
      });

      test('${puja.id}: every step says what to do', () {
        for (final section in c.sections) {
          expect(section.title, isNotEmpty, reason: puja.id);
          expect(section.steps, isNotEmpty, reason: section.title);
          for (final step in section.steps) {
            expect(step.heading, isNotEmpty, reason: section.title);
            expect(step.body, isNotEmpty, reason: step.heading);
          }
        }
      });

      test('${puja.id}: aarti and mantras are not blank', () {
        // An absent aarti is legitimate for a routine rather than a deity
        // puja; a PRESENT but empty one is a corpus bug, because the
        // screen renders the card off `aarti != null` alone.
        if (c.aarti != null) {
          expect(c.aarti!.title, isNotEmpty);
          expect(c.aarti!.text.trim(), isNotEmpty);
        }
        for (final m in c.mantras) {
          expect(m.title, isNotEmpty, reason: puja.id);
          expect(m.text.trim(), isNotEmpty, reason: m.title);
        }
      });
    }
  });

  test('the Satyanarayan katha is marked as summaries, not the katha', () {
    final puja = pujaFrom(corpus.firstWhere((r) => r['id'] == 'satyanarayan'));
    final katha = puja.content.katha;

    expect(katha, isNotNull);
    expect(katha!.chapters.length, 5);
    // The whole point. Someone performing the vrat must not mistake five
    // paragraphs for the katha they are supposed to hear, so the note is
    // load-bearing content, not decoration — and the screen only renders
    // the warning when isSummaryOnly is true.
    expect(katha.isSummaryOnly, isTrue);
    expect(katha.incompleteNote, contains('पूर्ण व्रत कथा होइनन्'));
    for (final ch in katha.chapters) {
      expect(ch.title, isNotEmpty);
      expect(ch.summary, isNotEmpty);
    }
  });

  test('pratah is the only puja without an aarti', () {
    // प्रातःकालीन नित्यकर्म is the morning routine — waking, snan,
    // surya arghya, tulsi — not worship of one deity, so there is no
    // aarti to sing at the end of it. Every other puja has one, and this
    // test is what makes dropping one elsewhere a failure rather than a
    // silently missing card.
    final without = [
      for (final rec in corpus)
        if (pujaFrom(rec).content.aarti == null) rec['id'],
    ];
    expect(without, ['pratah']);
  });

  test('only Satyanarayan carries a katha', () {
    for (final rec in corpus.where((r) => r['id'] != 'satyanarayan')) {
      expect(pujaFrom(rec).content.katha, isNull, reason: rec['id'] as String);
    }
  });

  test('the Shiva shivalinga caveat survives into the step', () {
    final puja = pujaFrom(corpus.firstWhere((r) => r['id'] == 'shiva'));
    final notes = [
      for (final s in puja.content.sections)
        for (final step in s.steps)
          if (step.note.isNotEmpty) step.note,
    ];
    expect(notes, hasLength(1));
    expect(notes.single, contains('परम्परा'));
  });

  group('malformed content does not take down the screen', () {
    Puja broken(String json) => Puja(
      id: 'x',
      order: 1,
      nameDevanagari: 'परीक्षण',
      subtitleDevanagari: '',
      icon: '',
      contentJson: json,
      updatedAt: 0,
    );

    test('invalid JSON yields an empty vidhi, not a throw', () {
      final c = broken('{not json').content;
      expect(c.sections, isEmpty);
      expect(c.stepCount, 0);
      expect(c.aarti, isNull);
    });

    test('a JSON array yields an empty vidhi', () {
      expect(broken('[]').content.sections, isEmpty);
    });

    test('wrongly typed fields are dropped, not crashed on', () {
      final c = broken(
        '{"materials": "not a list", "sections": 7, "aarti": "no"}',
      ).content;
      expect(c.materials, isEmpty);
      expect(c.sections, isEmpty);
      expect(c.aarti, isNull);
    });
  });

  // ── How the vidhi arrives ──────────────────────────────────────────────
  //
  // Two tools write `content_json`, in two different shapes: the REST
  // uploader writes a JSON string, the OneLabs admin writes a native
  // Firestore map (its editor parses the JSON in order to validate it).
  // Reading only the string shape meant an admin edit silently produced a
  // blank page for every reader, with nothing logged.
  group('content_json shape', () {
    const body = '{"purpose":"परीक्षण","materials":["फूल","धूप"]}';

    test('a JSON string is read as-is', () {
      final puja = Puja.fromFirestore('ganesh', {
        'name_devanagari': 'श्री गणेश पूजा',
        'content_json': body,
      });
      expect(puja.content.purpose, 'परीक्षण');
      expect(puja.content.materials, ['फूल', 'धूप']);
    });

    test('a Firestore map is re-encoded, not discarded', () {
      final puja = Puja.fromFirestore('ganesh', {
        'name_devanagari': 'श्री गणेश पूजा',
        'content_json': {
          'purpose': 'परीक्षण',
          'materials': ['फूल', 'धूप'],
        },
      });
      expect(puja.content.purpose, 'परीक्षण');
      expect(puja.content.materials, ['फूल', 'धूप']);
    });

    test('a missing, empty or wrongly typed body gives an empty vidhi', () {
      for (final raw in <Object?>[null, '', '   ', 42, true]) {
        final puja = Puja.fromFirestore('x', {'content_json': raw});
        expect(puja.content.purpose, isEmpty, reason: 'for $raw');
        expect(puja.content.sections, isEmpty, reason: 'for $raw');
      }
    });

    test('malformed JSON gives an empty vidhi rather than throwing', () {
      final puja = Puja.fromFirestore('x', {'content_json': '{"purpose":'});
      expect(puja.content.sections, isEmpty);
    });
  });
}
