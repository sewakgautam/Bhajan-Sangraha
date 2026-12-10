import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hive/hive.dart';

import 'devotional_text.dart';

part 'shlok.g.dart';

/// A Sanskrit shlok or stotra, from the `shloks` collection.
///
/// These were imported from Wikisource into `bhajans` under
/// `category: 'shlok'`, which was wrong in a way that cost something every
/// time it was touched: the home screen had to exclude them before it could
/// pick "today's bhajan", the website needed a lookup table so it would not
/// print "Shlok Bhajans", and the admin showed 345 stotra interleaved with
/// 78 Nepali bhajans in one list. A stotra is not a bhajan — it is not sung,
/// it has no tune, and it is in a different language — so it is its own
/// collection now.
///
/// Grouped by [deity] rather than by category. The import classifies every
/// text by the deity it addresses (see tools/import/build.py), which is how
/// somebody actually looks for one; `category` was always the constant
/// `'shlok'` and carried no information at all.
@HiveType(typeId: 6)
class Shlok extends HiveObject implements DevotionalText {
  @HiveField(0)
  @override
  final String id;

  @HiveField(1)
  @override
  final int number;

  @HiveField(2)
  @override
  final String titleDevanagari;

  @HiveField(3)
  @override
  final String titleRoman;

  @HiveField(4)
  final String textDevanagari;

  @HiveField(5)
  final String textRoman;

  /// The deity the text addresses: `shiv`, `vishnu`, `devi` … The grouping
  /// key for the list, matched in code, so it stays lowercase and stable.
  @HiveField(6)
  final String deity;

  /// `stotra`, `chalisa`, `stuti`, `shlok` … What kind of text it is, which
  /// is worth showing but is not what the list groups by.
  @HiveField(7)
  final String genre;

  @HiveField(8)
  final List<String> keywords;

  @HiveField(9)
  final String firstLineDevanagari;

  @HiveField(10)
  final String firstLineRoman;

  @HiveField(11)
  @override
  final String? sourceBook;

  @HiveField(12)
  @override
  final String? sourceAuthor;

  @HiveField(13)
  @override
  final String? sourcePublisher;

  @HiveField(14)
  @override
  final String? sourceYear;

  @HiveField(15)
  @override
  final int? sourcePage;

  @HiveField(16)
  final int updatedAt;

  @HiveField(17)
  @override
  final String? meaningDevanagari;

  @HiveField(18)
  @override
  final String? youtubeUrl;

  /// Where the text came from, e.g. a sa.wikisource.org page, and the
  /// licence it came under. Most of this corpus is CC BY-SA 4.0, whose
  /// attribution term is the reason both of these are stored per document
  /// rather than assumed for the collection.
  @HiveField(19)
  final String? sourceUrl;

  @HiveField(20)
  final String? sourceLicense;

  /// The language of [textDevanagari] — `sa` for almost all of these, `ne`
  /// for the handful of Nepali ones. Not a display string; a tag.
  @HiveField(21)
  final String lang;

  Shlok({
    required this.id,
    required this.number,
    required this.titleDevanagari,
    required this.titleRoman,
    required this.textDevanagari,
    required this.textRoman,
    required this.deity,
    required this.genre,
    required this.keywords,
    required this.firstLineDevanagari,
    required this.firstLineRoman,
    this.sourceBook,
    this.sourceAuthor,
    this.sourcePublisher,
    this.sourceYear,
    this.sourcePage,
    required this.updatedAt,
    this.meaningDevanagari,
    this.youtubeUrl,
    this.sourceUrl,
    this.sourceLicense,
    this.lang = 'sa',
  });

  @override
  String get bodyDevanagari => textDevanagari;

  @override
  String get bodyRoman => textRoman;

  /// Reads a document from the `shloks` collection.
  ///
  /// Every field falls back rather than throwing, unlike [Bhajan], which
  /// casts its required fields directly. The reason is the same one that
  /// applies to [Mantra]: these documents are editable by hand in the
  /// OneLabs admin, and a cast that throws here does not produce one broken
  /// shlok — it throws inside the map over the whole page of results and the
  /// list comes back empty.
  factory Shlok.fromFirestore(String id, Map<String, dynamic> data) {
    final updated = data['updated_at'];
    return Shlok(
      id: id,
      number: _intOf(data['number']) ?? 0,
      titleDevanagari: _textOf(data['title_devanagari']),
      titleRoman: _textOf(data['title_roman']),
      // `lyrics_*` is what the import wrote while these lived in `bhajans`,
      // and what the migration copies across unchanged — renaming 345
      // documents' fields to `text_*` would have been a second migration
      // for no gain. Read both, preferring the new name, so a document
      // re-keyed later still works.
      textDevanagari: _firstNonEmpty([
        data['text_devanagari'],
        data['lyrics_devanagari'],
      ]),
      textRoman: _firstNonEmpty([data['text_roman'], data['lyrics_roman']]),
      deity: _textOf(data['deity']),
      genre: _textOf(data['genre']),
      keywords: (data['keywords'] as List?)?.map(_textOf).toList() ?? const [],
      firstLineDevanagari: _textOf(data['first_line_devanagari']),
      firstLineRoman: _textOf(data['first_line_roman']),
      sourceBook: _nullIfEmpty(data['source_book']),
      sourceAuthor: _nullIfEmpty(data['source_author']),
      sourcePublisher: _nullIfEmpty(data['source_publisher']),
      sourceYear: _nullIfEmpty(data['source_year']),
      sourcePage: _intOf(data['source_page']),
      updatedAt: updated is Timestamp ? updated.millisecondsSinceEpoch : 0,
      meaningDevanagari: _nullIfEmpty(data['meaning_devanagari']),
      youtubeUrl: _nullIfEmpty(data['youtube_url']),
      sourceUrl: _nullIfEmpty(data['source_url']),
      sourceLicense: _nullIfEmpty(data['source_license']),
      lang: _textOf(data['lang']).isEmpty ? 'sa' : _textOf(data['lang']),
    );
  }

  static String _textOf(Object? raw) {
    if (raw == null) return '';
    if (raw is String) return raw.trim();
    return '$raw'.trim();
  }

  static String? _nullIfEmpty(Object? raw) {
    final text = _textOf(raw);
    return text.isEmpty ? null : text;
  }

  static String _firstNonEmpty(List<Object?> raws) {
    for (final raw in raws) {
      final text = _textOf(raw);
      if (text.isNotEmpty) return text;
    }
    return '';
  }

  /// Firestore's REST API represents an integer as a *string*
  /// (`{"integerValue": "108"}`); a document written by the admin can also
  /// arrive with a number typed into a text box.
  static int? _intOf(Object? raw) {
    if (raw == null) return null;
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return int.tryParse('$raw'.trim());
  }
}
