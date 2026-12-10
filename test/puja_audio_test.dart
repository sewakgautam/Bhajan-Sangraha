import 'package:bhajan_sangraha/models/puja.dart';
import 'package:bhajan_sangraha/models/puja_audio.dart';
import 'package:flutter_test/flutter_test.dart';

/// The audio index is a JSON string written by one language and read by
/// another — tools/import/upload_puja_audio.py produces it, Dart parses it —
/// so nothing about the seam is checked by either compiler. A field renamed
/// on one side shows up as a vidhi with no play buttons, or worse, as a
/// synthetic voice where a recitation was expected.
///
/// [realIndex] is a verbatim copy of what the uploader emitted for the
/// Ganesh puja, trimmed to a handful of clips and with one mantra marked
/// recorded — which is the state that matters, a recitation present for one
/// step and absent for its neighbour.
const realIndex =
    '{"clips":['
    '{"bytes":110160,"human":false,"id":"closing","kind":"closing",'
    '"path":"puja_audio/ganesh/closing.mp3"},'
    '{"bytes":108000,"human":false,"id":"intro","kind":"intro",'
    '"path":"puja_audio/ganesh/intro.mp3"},'
    '{"bytes":221616,"human":false,"id":"materials","kind":"materials",'
    '"path":"puja_audio/ganesh/materials.mp3"},'
    '{"bytes":12672,"human":false,"id":"section_00","kind":"section",'
    '"path":"puja_audio/ganesh/section_00.mp3","section":0},'
    '{"bytes":50400,"human":false,"id":"step_00_00","kind":"step",'
    '"path":"puja_audio/ganesh/step_00_00.mp3","section":0,"step":0},'
    '{"bytes":41184,"human":false,"id":"step_00_01","kind":"step",'
    '"path":"puja_audio/ganesh/step_00_01.mp3","section":0,"step":1},'
    '{"bytes":31000,"human":true,"id":"step_00_01_mantra",'
    '"kind":"step_mantra",'
    '"path":"puja_audio/ganesh/step_00_01_mantra.mp3","section":0,"step":1}'
    '],"voice":"ne-NP-SagarNeural"}';

void main() {
  group('PujaAudio.parse', () {
    test('reads the uploader\'s own output', () {
      final audio = PujaAudio.parse(realIndex);
      expect(audio.isEmpty, isFalse);
      expect(audio.voice, 'ne-NP-SagarNeural');
      expect(audio.clips.length, 7);
    });

    test('finds a step\'s instructions by its position on screen', () {
      final audio = PujaAudio.parse(realIndex);
      final clip = audio.step(0, 1);
      expect(clip, isNotNull);
      expect(clip!.path, 'puja_audio/ganesh/step_00_01.mp3');
      expect(clip.isHuman, isFalse);
      expect(clip.bytes, 41184);
    });

    test('a recited mantra is found, and is marked as a recording', () {
      final audio = PujaAudio.parse(realIndex);
      final clip = audio.stepMantra(0, 1);
      expect(clip, isNotNull);
      expect(clip!.isHuman, isTrue);
      expect(clip.kind, 'step_mantra');
    });

    test('an unrecorded mantra is absent, never synthesized', () {
      final audio = PujaAudio.parse(realIndex);
      // Step 0 has instructions but no recitation yet. The whole design
      // rests on this returning null rather than falling back to the
      // synthetic clip: a Nepali TTS voice reading Sanskrit mispronounces
      // it, and playing that to somebody mid-ritual is worse than silence.
      expect(audio.step(0, 0), isNotNull);
      expect(audio.stepMantra(0, 0), isNull);
    });

    test('the walkthrough is in listening order and excludes recitations', () {
      final audio = PujaAudio.parse(realIndex);
      final run = audio.walkthrough;

      expect(
        run.map((c) => c.id),
        ['intro', 'materials', 'section_00', 'step_00_00', 'step_00_01',
          'closing'],
      );
      // A walk-through is being told what to do; the recitation is a thing
      // somebody starts deliberately at the step they are on.
      expect(run.any((c) => c.isHuman), isFalse);
    });

    test('totalBytes covers the offline download prompt', () {
      final audio = PujaAudio.parse(realIndex);
      expect(audio.totalBytes, 110160 + 108000 + 221616 + 12672 + 50400 +
          41184 + 31000);
    });

    group('bad input is "no audio", never a crash', () {
      test('null and empty', () {
        expect(PujaAudio.parse(null).isEmpty, isTrue);
        expect(PujaAudio.parse('').isEmpty, isTrue);
        expect(PujaAudio.parse('   ').isEmpty, isTrue);
      });

      test('malformed JSON', () {
        expect(PujaAudio.parse('{"clips":').isEmpty, isTrue);
        expect(PujaAudio.parse('not json at all').isEmpty, isTrue);
      });

      test('right JSON, wrong shape', () {
        expect(PujaAudio.parse('[]').isEmpty, isTrue);
        expect(PujaAudio.parse('{"clips":{}}').isEmpty, isTrue);
        expect(PujaAudio.parse('{"voice":"x"}').isEmpty, isTrue);
      });

      test('a clip missing its id or path is dropped, the rest survive', () {
        final audio = PujaAudio.parse(
          '{"voice":"v","clips":['
          '{"id":"","path":"a.mp3"},'
          '{"id":"b","path":""},'
          '{"id":"step_00_00","kind":"step","path":"ok.mp3","section":0,'
          '"step":0}'
          ']}',
        );
        expect(audio.clips.keys, ['step_00_00']);
        expect(audio.step(0, 0)!.path, 'ok.mp3');
      });

      test('a step is found by its id, not by its section/step fields', () {
        // The clip id IS the contract between tts_pujas.py and this model:
        // `step_<section>_<step>`, zero-padded. The section/step numbers in
        // the index only order the walkthrough. A clip whose id does not
        // follow the convention is unreachable from the screen, however
        // well-labelled it is — which is what makes the generator's naming
        // worth a test of its own rather than a comment.
        final audio = PujaAudio.parse(
          '{"voice":"v","clips":['
          '{"id":"oddly_named","kind":"step","path":"x.mp3","section":0,'
          '"step":0}'
          ']}',
        );
        expect(audio.clips.length, 1);
        expect(audio.step(0, 0), isNull);
        expect(audio.byId('oddly_named'), isNotNull);
      });
    });
  });

  group('Puja.audioJsonOf', () {
    // audio_json arrives as a String from the uploader and as a native map
    // if anybody edits it in the OneLabs admin — the same two sources that
    // made content_json come back null once.
    test('a string passes through', () {
      expect(Puja.audioJsonOf(realIndex), realIndex);
    });

    test('a map is re-encoded rather than rejected', () {
      final out = Puja.audioJsonOf({
        'voice': 'ne-NP-SagarNeural',
        'clips': [
          {'id': 'intro', 'kind': 'intro', 'path': 'puja_audio/x/intro.mp3'},
        ],
      });
      expect(out, isNotNull);
      final audio = PujaAudio.parse(out);
      expect(audio.clips.length, 1);
      expect(audio.voice, 'ne-NP-SagarNeural');
    });

    test('nothing at all stays null, which is the normal case', () {
      expect(Puja.audioJsonOf(null), isNull);
      expect(Puja.audioJsonOf(''), isNull);
      expect(Puja.audioJsonOf(42), isNull);
    });
  });

  group('a puja with no audio', () {
    test('shows no play buttons rather than failing to open', () {
      final puja = Puja(
        id: 'ganesh',
        order: 1,
        nameDevanagari: 'श्री गणेश पूजा',
        subtitleDevanagari: '',
        icon: 'ganesh',
        contentJson: '{}',
        updatedAt: 0,
      );
      expect(puja.audioJson, isNull);
      expect(puja.audio.isEmpty, isTrue);
      expect(puja.audio.walkthrough, isEmpty);
      expect(puja.audio.step(0, 0), isNull);
    });
  });
}
