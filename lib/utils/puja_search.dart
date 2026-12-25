import '../models/puja.dart';

/// Folds spelling variants together, so that पुजा finds पूजा and "pooja",
/// "Laxmi" and "siva" find puja, Lakshmi and Shiva. The same rules as the
/// website's lib/fold.ts. The result is for comparing, never for showing.
String fold(String text) {
  var s = text.toLowerCase().replaceAll(RegExp('[\u093c\u200c\u200dँं]'), '');
  for (final (from, to) in _folds) {
    s = s.replaceAll(from, to);
  }
  return s
      .replaceAllMapped(RegExp(r'([a-z])\1'), (m) => m[1]!)
      .replaceAll(RegExp(r'[^a-z0-9\u0900-\u097f]+'), ' ')
      // The silent final a (Shiva/Shiv), and भगवान् for भगवान.
      .replaceAllMapped(RegExp(r'([a-z]{2,})a(?= |$)'), (m) => m[1]!)
      .replaceAll(RegExp(r'्(?= |$)'), '')
      .trim();
}

final _folds = [
  ('ी', 'ि'),
  ('ू', 'ु'),
  ('ई', 'इ'),
  ('ऊ', 'उ'),
  (RegExp('[शष]'), 'स'),
  ('व', 'ब'),
  ('x', 'ksh'),
  ('ee', 'i'),
  ('oo', 'u'),
  ('sh', 's'),
  (RegExp('[vw]'), 'b'),
  ('ph', 'f'),
  ('z', 'j'),
];

const _letters = {
  'क': 'k', 'ख': 'kh', 'ग': 'g', 'घ': 'gh', 'ङ': 'n', 'च': 'ch', //
  'छ': 'chh', 'ज': 'j', 'झ': 'jh', 'ञ': 'n', 'ट': 't', 'ठ': 'th',
  'ड': 'd', 'ढ': 'dh', 'ण': 'n', 'त': 't', 'थ': 'th', 'द': 'd',
  'ध': 'dh', 'न': 'n', 'प': 'p', 'फ': 'ph', 'ब': 'b', 'भ': 'bh',
  'म': 'm', 'य': 'y', 'र': 'r', 'ल': 'l', 'व': 'v', 'श': 'sh',
  'ष': 'sh', 'स': 's', 'ह': 'h',
};
const _vowels = {
  'अ': 'a', 'आ': 'a', 'इ': 'i', 'ई': 'i', 'उ': 'u', 'ऊ': 'u', 'ऋ': 'ri', //
  'ए': 'e', 'ऐ': 'ai', 'ओ': 'o', 'औ': 'au', 'ा': 'a', 'ि': 'i', 'ी': 'i',
  'ु': 'u', 'ू': 'u', 'ृ': 'ri', 'े': 'e', 'ै': 'ai', 'ो': 'o', 'ौ': 'au',
  'ं': 'n', 'ँ': 'n',
};

/// Devanagari in plain Roman letters, so a puja added without keywords can
/// still be found by somebody typing Roman.
String romanize(String text) {
  final out = StringBuffer();
  final chars = text.split('');
  for (var i = 0; i < chars.length; i++) {
    final letter = _letters[chars[i]];
    if (letter == null) {
      out.write(_vowels[chars[i]] ?? (chars[i] == '्' ? '' : chars[i]));
      continue;
    }
    out.write(letter);
    final next = i + 1 < chars.length ? chars[i + 1] : '';
    if (!RegExp('[ािीुूृेैोौ्]').hasMatch(next)) out.write('a');
  }
  return out.toString();
}

/// Words nearly every puja has. They say nothing about which one is wanted,
/// so they count only when nothing else was typed.
final _common = {
  for (final w in ['puja', 'vidhi', 'पूजा', 'विधि', 'ko', 'को', 'the', 'of'])
    fold(w),
};

/// The pujas matching [typed], best first. Every word typed has to be found;
/// a match in the name counts most, then keywords, then the subtitle and the
/// category, then what is written inside the vidhi.
///
/// [categoryNames] are the headings a category is known by, in any language.
List<Puja> searchPujas(
  List<Puja> pujas,
  String typed, {
  List<String> Function(String category)? categoryNames,
}) {
  final all = fold(typed).split(' ').where((w) => w.isNotEmpty).toList();
  final telling = all.where((w) => !_common.contains(w)).toList();
  final words = telling.isEmpty ? all : telling;
  if (words.isEmpty) return const [];

  final fields = [
    for (final p in pujas)
      [
        '${p.nameDevanagari} ${romanize(p.nameDevanagari)}',
        p.keywords.join(' '),
        [
          p.subtitleDevanagari,
          romanize(p.subtitleDevanagari),
          ...?categoryNames?.call(p.categoryKey),
        ].join(' '),
        '${p.content.purpose} ${p.content.materials.join(' ')}',
      ].map((f) => fold(f).split(' ')).toList(),
  ];

  // A near miss ("ganehs") is tried only when nothing matches as typed, so
  // it never pushes a wrong puja in beside the right one.
  for (final near in [false, true]) {
    final found = <(int, int)>[];
    for (var i = 0; i < pujas.length; i++) {
      var total = 0;
      for (final w in words) {
        final score = _score(fields[i], w, near);
        if (score == null) {
          total = -1;
          break;
        }
        total += score;
      }
      if (total >= 0) found.add((total, i));
    }
    if (found.isEmpty) continue;
    // By score, then in list order.
    found.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
    return [for (final (_, i) in found) pujas[i]];
  }
  return const [];
}

/// Lower is better. Null when [word] is nowhere in [fields].
int? _score(List<List<String>> fields, String word, bool near) {
  for (var f = 0; f < fields.length; f++) {
    final here = fields[f];
    if (near) {
      // Not inside the long text of the vidhi: something there is always a
      // letter away.
      if (f < 3 && word.length >= 4 && here.any((w) => _startsNear(w, word))) {
        return f * 3;
      }
      continue;
    }
    if (here.contains(word)) return f * 3;
    if (here.any((w) => w.startsWith(word))) return f * 3 + 1;
    if (word.length >= 3 && here.any((w) => w.contains(word))) return f * 3 + 2;
  }
  return null;
}

/// Whether [text] opens with [word], give or take a letter: "tulsi" finds
/// "tulasiko".
bool _startsNear(String text, String word) => [
  for (var n = word.length - 1; n <= word.length + 1; n++)
    if (n <= text.length) text.substring(0, n),
].any((start) => _oneAway(start, word));

/// Whether one letter added, dropped, changed or swapped with its neighbour
/// turns [a] into [b].
bool _oneAway(String a, String b) {
  if ((a.length - b.length).abs() > 1) return false;
  var i = 0;
  while (i < a.length && i < b.length && a[i] == b[i]) {
    i++;
  }
  String from(String s, int at) => at >= s.length ? '' : s.substring(at);
  if (a.length != b.length) {
    return a.length > b.length
        ? from(a, i + 1) == from(b, i)
        : from(a, i) == from(b, i + 1);
  }
  if (from(a, i + 1) == from(b, i + 1)) return true;
  return i + 1 < a.length &&
      a[i] == b[i + 1] &&
      a[i + 1] == b[i] &&
      from(a, i + 2) == from(b, i + 2);
}
