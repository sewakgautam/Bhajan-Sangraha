import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hive/hive.dart';

part 'gita_quote.g.dart';

@HiveType(typeId: 3)
class GitaQuote extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final int number;

  @HiveField(2)
  final String textDevanagari;

  @HiveField(3)
  final String? textRoman;

  @HiveField(4)
  final String? meaningDevanagari;

  @HiveField(5)
  final String? chapterVerse;

  @HiveField(6)
  final int updatedAt;

  /// Numeric chapter/verse, kept separately from [chapterVerse] (the
  /// Devanagari display string) so the list can be sorted correctly —
  /// [chapterVerse] alone can't be sorted numerically since its digits are
  /// Devanagari, not ASCII.
  @HiveField(7)
  final int chapter;

  @HiveField(8)
  final int verse;

  /// Who speaks this verse, as one of [GitaSpeaker]'s codes.
  ///
  /// The Gita is a conversation, and a verse read without knowing whose
  /// mouth it is in can be read as the exact opposite of what it says —
  /// Arjuna's despair in chapter 1 is not teaching. The speaker is part of
  /// the Sanskrit text itself (`arjuna uväca`, `çré-bhagavän uväca`), not an
  /// interpretation, so it can be carried as data.
  ///
  /// Null for a verse imported before the field existed.
  @HiveField(9)
  final String? speaker;

  /// The chapter's own title — "अर्जुनविषादयोग" — when the corpus carries
  /// one. [GitaChapters] holds a fallback for all eighteen, so the chapter
  /// list never shows a bare number.
  @HiveField(10)
  final String? chapterName;

  /// A longer Nepali explanation, below the plain meaning.
  ///
  /// Separate from [meaningDevanagari] on purpose: the meaning is what the
  /// line says, this is what it is getting at. Most verses have the first
  /// and not the second, and the detail screen shows whichever it has.
  @HiveField(11)
  final String? explanation;

  GitaQuote({
    required this.id,
    required this.number,
    required this.textDevanagari,
    this.textRoman,
    this.meaningDevanagari,
    this.chapterVerse,
    required this.updatedAt,
    required this.chapter,
    required this.verse,
    this.speaker,
    this.chapterName,
    this.explanation,
  });

  factory GitaQuote.fromFirestore(String id, Map<String, dynamic> data) {
    final updatedAtRaw = data['updated_at'];
    return GitaQuote(
      id: id,
      number: (data['number'] as num?)?.toInt() ?? 0,
      textDevanagari: data['text_devanagari'] as String,
      textRoman: data['text_roman'] as String?,
      meaningDevanagari: data['meaning_devanagari'] as String?,
      chapterVerse: data['chapter_verse'] as String?,
      updatedAt: updatedAtRaw is Timestamp
          ? updatedAtRaw.millisecondsSinceEpoch
          : 0,
      chapter: (data['chapter'] as num?)?.toInt() ?? 0,
      verse: (data['verse'] as num?)?.toInt() ?? 0,
      speaker: data['speaker'] as String?,
      chapterName: data['chapter_name'] as String?,
      explanation: data['explanation'] as String?,
    );
  }

  /// True when there is something to show beyond the verse and its meaning,
  /// i.e. when opening the detail screen earns the tap.
  /// The verse number, or the span for the entries that hold several verses.
  ///
  /// [verse] is a single number, so "अध्याय ४ - श्लोक ७-८" was shown as verse 7
  /// alone. The span is only in [chapterVerse], in Devanagari digits; they
  /// are turned back into plain ones here so the caller can write them in
  /// whichever script the app is in.
  String get verseSpan {
    final match = RegExp(
      r'([0-9०-९]+)\s*[-–]\s*([0-9०-९]+)\s*$',
    ).firstMatch(chapterVerse ?? '');
    if (match == null) return '$verse';
    return '${_plainDigits(match.group(1)!)}-${_plainDigits(match.group(2)!)}';
  }

  static String _plainDigits(String s) => s.replaceAllMapped(
    RegExp('[०-९]'),
    (m) => '${m.group(0)!.codeUnitAt(0) - 0x0966}',
  );

  bool get hasDetail =>
      (explanation?.trim().isNotEmpty ?? false) ||
      (textRoman?.trim().isNotEmpty ?? false) ||
      speaker != null;
}

/// The four voices in the Bhagavad Gita.
///
/// Codes, not display strings: the line a reader sees ("श्रीकृष्णले
/// अर्जुनलाई भन्नुहुन्छ") is localised, so the stored value has to be
/// language-free.
class GitaSpeaker {
  GitaSpeaker._();

  static const krishna = 'krishna';
  static const arjuna = 'arjuna';
  static const sanjaya = 'sanjaya';
  static const dhritarashtra = 'dhritarashtra';
}
