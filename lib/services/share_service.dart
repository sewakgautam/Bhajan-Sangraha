import 'package:share_plus/share_plus.dart';

import '../models/devotional_text.dart';
import '../models/mantra.dart';

class ShareService {
  ShareService._();

  static const String _playStoreUrl =
      'https://play.google.com/store/apps/details?id=com.pahadilabs.bhajan_sangraha';

  static String formatText(DevotionalText bhajan) {
    final sourceLines = <String>[
      if ((bhajan.sourceBook ?? '').isNotEmpty)
        'स्रोत / Source: ${bhajan.sourceBook}',
      if ((bhajan.sourceAuthor ?? '').isNotEmpty)
        'लेखक / Author: ${bhajan.sourceAuthor}',
      if ((bhajan.sourcePublisher ?? '').isNotEmpty)
        'प्रकाशक / Publisher: ${bhajan.sourcePublisher}',
    ];

    return [
      bhajan.titleDevanagari,
      bhajan.titleRoman,
      '',
      bhajan.bodyDevanagari,
      '',
      '—',
      '',
      bhajan.bodyRoman,
      '',
      '—',
      if (sourceLines.isNotEmpty) sourceLines.join('\n'),
      '',
      'Shared from Bhajan Sangraha',
      _playStoreUrl,
    ].join('\n');
  }

  static Future<void> share(DevotionalText bhajan) {
    return Share.share(formatText(bhajan));
  }

  /// A mantra, shared as text.
  ///
  /// The meaning travels with it. A mantra forwarded on its own is a line
  /// of Sanskrit most recipients cannot read and none can check; with the
  /// Nepali meaning and the jap count attached it is the same thing the
  /// app shows, which is the only version worth passing on.
  static String formatMantraText(Mantra mantra) {
    return [
      mantra.titleDevanagari,
      if (mantra.titleRoman.isNotEmpty) mantra.titleRoman,
      '',
      mantra.textDevanagari,
      if (mantra.textRoman.isNotEmpty) ...['', mantra.textRoman],
      if (mantra.meaningDevanagari.isNotEmpty) ...[
        '',
        '—',
        '',
        'अर्थ / Meaning: ${mantra.meaningDevanagari}',
      ],
      if (mantra.hasJapCount) 'जप / Repetitions: ${mantra.japCount}',
      '',
      'Shared from Bhajan Sangraha',
      _playStoreUrl,
    ].join('\n');
  }

  static Future<void> shareMantra(Mantra mantra) {
    return Share.share(formatMantraText(mantra));
  }
}
