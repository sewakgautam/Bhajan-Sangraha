/// What the reader screen needs, whatever kind of text it is.
///
/// A bhajan is sung, a shlok is recited, and they are separate entities in
/// separate Firestore collections with separate caches — but they are *read*
/// the same way: a title, the Devanagari, the transliteration beneath it, an
/// optional meaning, an optional recitation video, and the provenance the
/// licence obliges us to show.
///
/// This exists so that staying one reader screen does not mean staying one
/// collection. Before shloks were split out of `bhajans`, the detail screen,
/// [ShareService] and [AttributionBlock] all took a `Bhajan`, which is why
/// 345 Sanskrit stotra had to pretend to be bhajans to be readable at all.
/// They now implement this instead.
///
/// Deliberately getters only. An implementation is a cached, immutable
/// record of what a collection holds; nothing on a read path should be able
/// to mutate one.
abstract class DevotionalText {
  /// The Firestore document id, and the key a bookmark is stored under.
  String get id;

  /// Its position in its own collection's numbering. Shown as `#12`.
  /// Bhajans and shloks number independently — they are different sequences.
  int get number;

  String get titleDevanagari;
  String get titleRoman;

  /// The text itself, which is the point of the page.
  String get bodyDevanagari;

  /// The transliteration, shown beneath the Devanagari and never instead of
  /// it: somebody who cannot read the script still has to say the words
  /// correctly.
  String get bodyRoman;

  /// A Nepali gloss, where one exists.
  String? get meaningDevanagari;

  /// A recitation or performance. Null or unparseable means no video card.
  String? get youtubeUrl;

  String? get sourceBook;
  String? get sourceAuthor;
  String? get sourcePublisher;
  String? get sourceYear;
  int? get sourcePage;
}
