/// The eighteen chapters of the Bhagavad Gita, by name.
///
/// These titles are the Gita's own colophons — "इति श्रीमद्भगवद्गीतासु …
/// अर्जुनविषादयोगो नाम प्रथमोऽध्यायः" closes chapter one — so they are part
/// of the text rather than any one edition's editorial choice, and they can
/// be shipped in the app instead of waiting on the corpus.
///
/// They are a FALLBACK. A quote that carries its own [GitaQuote.chapterName]
/// wins, so a corrected or differently-vocalised title can be pushed from
/// Firestore without an app release.
class GitaChapters {
  GitaChapters._();

  static const count = 18;

  /// Devanagari titles, chapter 1 first.
  static const _devanagari = <String>[
    'अर्जुनविषादयोग',
    'साङ्ख्ययोग',
    'कर्मयोग',
    'ज्ञानकर्मसंन्यासयोग',
    'कर्मसंन्यासयोग',
    'आत्मसंयमयोग',
    'ज्ञानविज्ञानयोग',
    'अक्षरब्रह्मयोग',
    'राजविद्याराजगुह्ययोग',
    'विभूतियोग',
    'विश्वरूपदर्शनयोग',
    'भक्तियोग',
    'क्षेत्रक्षेत्रज्ञविभागयोग',
    'गुणत्रयविभागयोग',
    'पुरुषोत्तमयोग',
    'दैवासुरसम्पद्विभागयोग',
    'श्रद्धात्रयविभागयोग',
    'मोक्षसंन्यासयोग',
  ];

  /// What each chapter is about, in English, for the English build. Not a
  /// translation of the title so much as what a reader needs to recognise
  /// it by.
  static const _english = <String>[
    "Arjuna's despair",
    'Knowledge of the self',
    'The path of action',
    'Knowledge, action and renunciation',
    'Renouncing the fruits of action',
    'The path of meditation',
    'Knowledge and realisation',
    'The imperishable absolute',
    'The most confidential knowledge',
    "The Lord's splendour",
    'The universal form',
    'The path of devotion',
    'The field and its knower',
    'The three modes of nature',
    'The supreme person',
    'The divine and the demonic',
    'The three kinds of faith',
    'Renunciation and liberation',
  ];

  static bool isValid(int chapter) => chapter >= 1 && chapter <= count;

  /// The Devanagari title, or null for a chapter number outside 1–18 —
  /// which is what a quote with an unset `chapter` field looks like.
  static String? devanagari(int chapter) =>
      isValid(chapter) ? _devanagari[chapter - 1] : null;

  static String? english(int chapter) =>
      isValid(chapter) ? _english[chapter - 1] : null;

  /// The title in the script the app is being read in.
  static String? named(int chapter, String languageCode) =>
      languageCode == 'ne' ? devanagari(chapter) : english(chapter);
}
