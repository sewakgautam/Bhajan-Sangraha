import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hive/hive.dart';

part 'mantra.g.dart';

/// One mantra, with the practice around it.
///
/// ## Why this is not a Bhajan
///
/// All twelve of these used to live inside a single bhajan — `bhajan-066`,
/// "नित्य मन्त्र संग्रह", filed under the `other` category with every
/// mantra pasted end to end into one `lyrics_devanagari` field. That made
/// them unreachable in the only ways that matter: you could not open the
/// गायत्री मन्त्र on its own, could not bookmark it, and a search for
/// "मृत्युञ्जय" landed you at the top of a wall of text to scroll through.
///
/// Giving them their own type rather than their own bhajan category is
/// about the fields. A mantra carries things a bhajan has nowhere to put —
/// [japCount], [bestTime], [benefit], [deity] — and lacks nearly
/// everything a bhajan is keyed on: it has no verse structure, no first
/// line worth indexing, no source book or page, no tune. Filing it as a
/// bhajan meant leaving two thirds of the practice undocumented because
/// there was no field for it.
///
/// Contrast [Puja], whose body travels as one JSON string because it is
/// deeply nested and only ever read whole. A mantra is flat, and every one
/// of its fields is read on its own — the list shows the title and the jap
/// count, the detail screen shows the rest — so these are real fields.
@HiveType(typeId: 5)
class Mantra extends HiveObject {
  @HiveField(0)
  final String id;

  /// Display order across the whole collection.
  ///
  /// Deities are kept contiguous in this ordering — all the गणेश mantras,
  /// then all the शिव ones — because the list screen draws a group header
  /// whenever [deity] differs from the previous row. A deity split across
  /// two runs would be given two headers. `tools/import/mantras.json` is
  /// validated for this when it is built.
  @HiveField(1)
  final int order;

  /// Which deity this mantra belongs to, as a key.
  ///
  /// A key rather than a display string so the grouping can be reasoned
  /// about in code, and so a mantra can be found by deity later without
  /// matching Devanagari.
  @HiveField(2)
  final String deity;

  /// The deity's name as it is shown in the group header.
  ///
  /// Carried as data beside [deity] instead of being looked up from a map
  /// in the app: adding a देवता to the corpus should not require a release,
  /// and these names are Devanagari in both locales — the app is Nepali and
  /// English, but a mantra's देवता is not translated into English in any
  /// register a reader of this screen would expect.
  @HiveField(3)
  final String deityDevanagari;

  @HiveField(4)
  final String titleDevanagari;

  @HiveField(5)
  final String titleRoman;

  @HiveField(6)
  final String textDevanagari;

  /// The transliteration. Shown beneath the Devanagari, never instead of
  /// it — somebody who cannot read Devanagari still needs to say the words
  /// correctly, and a mantra said wrong is the one thing this screen is
  /// supposed to prevent.
  @HiveField(7)
  final String textRoman;

  @HiveField(8)
  final String meaningDevanagari;

  /// How many repetitions the practice calls for — 108, 21, 11, 3.
  ///
  /// 0 where no count is prescribed, which the UI reads as "do not show a
  /// count" rather than as "zero repetitions".
  @HiveField(9)
  final int japCount;

  @HiveField(10)
  final String bestTime;

  /// What the mantra is recited for.
  ///
  /// Written as what the tradition holds, not as a promise — "आरोग्य र
  /// दीर्घायुका लागि जप गरिन्छ", not "this will cure illness". The
  /// distinction matters most on [mahamrityunjaya], which people do reach
  /// for when somebody is seriously ill.
  @HiveField(11)
  final String benefit;

  @HiveField(12)
  final int updatedAt;

  /// A YouTube recitation of this mantra, or empty where there is none.
  ///
  /// Not every mantra has one and none is required: the video card only
  /// appears when this field holds a URL the player can resolve an id
  /// from. The same `youtube_url` key and the same shared player as a
  /// bhajan — somebody who wants to hear the मृत्युञ्जय said correctly is
  /// doing exactly what they do on a bhajan page, and the player survives
  /// leaving this screen for the same reason it does there.
  ///
  /// Added as field 13 after the first release, so an adapter reading a
  /// mantra written by an older build finds nothing here and falls back to
  /// empty rather than throwing.
  @HiveField(13)
  final String youtubeUrl;

  Mantra({
    required this.id,
    required this.order,
    required this.deity,
    required this.deityDevanagari,
    required this.titleDevanagari,
    required this.titleRoman,
    required this.textDevanagari,
    required this.textRoman,
    required this.meaningDevanagari,
    required this.japCount,
    required this.bestTime,
    required this.benefit,
    required this.updatedAt,
    this.youtubeUrl = '',
  });

  /// Reads a document from the `mantras` collection.
  ///
  /// Every field falls back rather than throwing. A mantra missing its
  /// `best_time` should render without that row, not take down the list it
  /// is sitting in — and unlike a bhajan, these documents are also
  /// editable from the OneLabs admin, where a field can be cleared or
  /// typed into the wrong box by hand. See [_textOf] and [_intOf].
  factory Mantra.fromFirestore(String id, Map<String, dynamic> data) {
    final updated = data['updated_at'];
    return Mantra(
      id: id,
      order: _intOf(data['order']),
      deity: _textOf(data['deity']),
      deityDevanagari: _textOf(data['deity_devanagari']),
      titleDevanagari: _textOf(data['title_devanagari']),
      titleRoman: _textOf(data['title_roman']),
      textDevanagari: _textOf(data['text_devanagari']),
      textRoman: _textOf(data['text_roman']),
      meaningDevanagari: _textOf(data['meaning_devanagari']),
      japCount: _intOf(data['jap_count']),
      bestTime: _textOf(data['best_time']),
      benefit: _textOf(data['benefit']),
      updatedAt: updated is Timestamp ? updated.millisecondsSinceEpoch : 0,
      youtubeUrl: _textOf(data['youtube_url']),
    );
  }

  /// A text field, trimmed, whatever shape it arrived in.
  ///
  /// `as String?` would have been enough for the uploader, which always
  /// writes strings. It is NOT enough for the OneLabs admin, where a field
  /// is typed by hand into a form — and a cast that throws here does not
  /// produce one broken mantra, it throws inside the map over the whole
  /// snapshot and the mantra list comes back empty. Non-strings are
  /// stringified rather than dropped: a `jap_count` typed into the title
  /// should show up as wrong, which gets it fixed, rather than vanish.
  static String _textOf(Object? raw) {
    if (raw == null) return '';
    if (raw is String) return raw.trim();
    return '$raw'.trim();
  }

  /// An integer field, however it arrived.
  ///
  /// Firestore's REST API represents an integer as a *string*
  /// (`{"integerValue": "108"}`), and while cloud_firestore unwraps that
  /// for us, a count typed into the admin as text does not get unwrapped
  /// by anybody. 0 for anything unparseable, which the UI reads as "no
  /// count to show".
  static int _intOf(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim()) ?? 0;
    return 0;
  }

  /// Whether this mantra has a recitation to offer.
  bool get hasVideo => youtubeUrl.isNotEmpty;

  /// Whether a jap count is worth showing.
  bool get hasJapCount => japCount > 0;

  /// Whether the detail screen has anything below the text and meaning.
  bool get hasPractice =>
      hasJapCount || bestTime.isNotEmpty || benefit.isNotEmpty;
}
