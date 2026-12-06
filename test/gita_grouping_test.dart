import 'package:bhajan_sangraha/models/gita_chapter.dart';
import 'package:bhajan_sangraha/models/gita_quote.dart';
import 'package:bhajan_sangraha/screens/gita_quotes_screen.dart';
import 'package:flutter_test/flutter_test.dart';

GitaQuote quote({
  required int chapter,
  required int verse,
  int? number,
  String? chapterName,
}) => GitaQuote(
  id: 'bg-$chapter-$verse',
  number: number ?? verse,
  textDevanagari: 'पङ्क्ति $chapter.$verse',
  updatedAt: 0,
  chapter: chapter,
  verse: verse,
  chapterName: chapterName,
);

void main() {
  group('groupGitaByChapter', () {
    test('groups by chapter and orders chapters and verses', () {
      final groups = groupGitaByChapter([
        quote(chapter: 2, verse: 47),
        quote(chapter: 1, verse: 2),
        quote(chapter: 2, verse: 1),
        quote(chapter: 1, verse: 1),
      ]);

      expect(groups.map((g) => g.chapter), [1, 2]);
      expect(groups[0].quotes.map((q) => q.verse), [1, 2]);
      expect(groups[1].quotes.map((q) => q.verse), [1, 47]);
    });

    test('verses with no chapter are bucketed last, not first', () {
      // A quote whose `chapter` was never set in Firestore arrives as 0.
      // Sorted naively that puts it above chapter one, which would open the
      // Bhagavad Gita on a leftovers pile.
      final groups = groupGitaByChapter([
        quote(chapter: 0, verse: 0),
        quote(chapter: 18, verse: 66),
        quote(chapter: 1, verse: 1),
      ]);

      expect(groups.map((g) => g.chapter), [1, 18, 0]);
      expect(groups.last.isNumbered, isFalse);
    });

    test('a chapter outside 1-18 is treated as unnumbered', () {
      final groups = groupGitaByChapter([quote(chapter: 23, verse: 4)]);

      expect(groups.single.chapter, 0);
      expect(groups.single.isNumbered, isFalse);
      expect(groups.single.title('ne'), isNull);
    });

    test('a title from the corpus wins over the built-in one', () {
      final groups = groupGitaByChapter([
        quote(chapter: 1, verse: 1),
        quote(chapter: 1, verse: 2, chapterName: 'अर्जुन विषाद योग'),
      ]);

      expect(groups.single.title('ne'), 'अर्जुन विषाद योग');
    });

    test('falls back to the built-in title when the corpus has none', () {
      final groups = groupGitaByChapter([quote(chapter: 2, verse: 47)]);

      expect(groups.single.title('ne'), GitaChapters.devanagari(2));
      expect(groups.single.title('en'), GitaChapters.english(2));
    });

    test('ties on verse are broken by number, so order is stable', () {
      final groups = groupGitaByChapter([
        quote(chapter: 1, verse: 16, number: 20),
        quote(chapter: 1, verse: 16, number: 17),
      ]);

      expect(groups.single.quotes.map((q) => q.number), [17, 20]);
    });
  });

  group('GitaChapters', () {
    test('names all eighteen chapters in both languages', () {
      for (var c = 1; c <= GitaChapters.count; c++) {
        expect(GitaChapters.devanagari(c), isNotEmpty, reason: 'chapter $c');
        expect(GitaChapters.english(c), isNotEmpty, reason: 'chapter $c');
      }
    });

    test('rejects chapter numbers the Gita does not have', () {
      expect(GitaChapters.isValid(0), isFalse);
      expect(GitaChapters.isValid(19), isFalse);
      expect(GitaChapters.devanagari(19), isNull);
      expect(GitaChapters.named(0, 'ne'), isNull);
    });
  });
}
