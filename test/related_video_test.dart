import 'package:bhajan_sangraha/models/bhajan.dart';
import 'package:flutter_test/flutter_test.dart';

Bhajan _bhajan({String? author, String? video}) =>
    Bhajan.fromFirestore('bhajan-1', {
      'title_devanagari': 'क',
      'lyrics_devanagari': 'क',
      'source_author': author,
      'youtube_url': video,
    });

void main() {
  const video = 'https://www.youtube.com/watch?v=q5PmN7SuUkY';

  test('our own words with a video are marked as a related video', () {
    expect(
      _bhajan(
        author: 'Bhajan Sangraha (new text, 2026)',
        video: video,
      ).isVideoRelated,
      isTrue,
    );
  });

  test('a real recording, or no video at all, is not', () {
    expect(_bhajan(author: 'Surdas', video: video).isVideoRelated, isFalse);
    expect(_bhajan(video: video).isVideoRelated, isFalse);
    expect(
      _bhajan(author: 'Bhajan Sangraha (new text, 2026)').isVideoRelated,
      isFalse,
    );
  });
}
