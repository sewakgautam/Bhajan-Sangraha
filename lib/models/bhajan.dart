import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hive/hive.dart';

import 'devotional_text.dart';

part 'bhajan.g.dart';

/// A sung bhajan or aarti, from the `bhajans` collection.
///
/// Sanskrit shlok and stotra used to live here too under
/// `category: 'shlok'`, which is why the home screen once had to filter
/// them out before it could offer "today's bhajan". They are [Shlok] now,
/// in their own collection — a `category` here is always a deity or `aarti`.
@HiveType(typeId: 0)
class Bhajan extends HiveObject implements DevotionalText {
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
  final String lyricsDevanagari;

  @HiveField(5)
  final String lyricsRoman;

  @HiveField(6)
  final String category;

  @HiveField(7)
  final List<String> keywords;

  @HiveField(8)
  final String firstLineDevanagari;

  @HiveField(9)
  final String firstLineRoman;

  @HiveField(10)
  @override
  final String? sourceBook;

  @HiveField(11)
  @override
  final String? sourceAuthor;

  @HiveField(12)
  @override
  final String? sourcePublisher;

  @HiveField(13)
  @override
  final String? sourceYear;

  @HiveField(14)
  @override
  final int? sourcePage;

  @HiveField(15)
  final int updatedAt;

  @HiveField(16)
  @override
  final String? meaningDevanagari;

  @HiveField(17)
  @override
  final String? youtubeUrl;

  Bhajan({
    required this.id,
    required this.number,
    required this.titleDevanagari,
    required this.titleRoman,
    required this.lyricsDevanagari,
    required this.lyricsRoman,
    required this.category,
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
  });

  /// [DevotionalText]'s name for [lyricsDevanagari]. A bhajan has lyrics
  /// because it is sung; the interface says "body" because a shlok is not.
  @override
  String get bodyDevanagari => lyricsDevanagari;

  @override
  String get bodyRoman => lyricsRoman;

  /// Whether the video is another bhajan on the same theme. Words we wrote
  /// ourselves carry this author, and nobody has recorded them yet. Read
  /// from the author rather than a new field so copies already on the phone
  /// answer correctly without being downloaded again.
  bool get isVideoRelated =>
      youtubeUrl != null &&
      (sourceAuthor?.startsWith('Bhajan Sangraha') ?? false);

  factory Bhajan.fromFirestore(String id, Map<String, dynamic> data) {
    final updatedAtRaw = data['updated_at'];
    return Bhajan(
      id: id,
      number: (data['number'] as num?)?.toInt() ?? 0,
      titleDevanagari: data['title_devanagari'] as String,
      titleRoman: data['title_roman'] as String? ?? '',
      lyricsDevanagari: data['lyrics_devanagari'] as String,
      lyricsRoman: data['lyrics_roman'] as String? ?? '',
      category: data['category'] as String? ?? '',
      keywords: List<String>.from(data['keywords'] as List? ?? const []),
      firstLineDevanagari: data['first_line_devanagari'] as String? ?? '',
      firstLineRoman: data['first_line_roman'] as String? ?? '',
      sourceBook: data['source_book'] as String?,
      sourceAuthor: data['source_author'] as String?,
      sourcePublisher: data['source_publisher'] as String?,
      sourceYear: data['source_year'] as String?,
      sourcePage: (data['source_page'] as num?)?.toInt(),
      updatedAt: updatedAtRaw is Timestamp ? updatedAtRaw.millisecondsSinceEpoch : 0,
      meaningDevanagari: data['meaning_devanagari'] as String?,
      youtubeUrl: data['youtube_url'] as String?,
    );
  }
}
