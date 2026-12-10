/// Feature keys for [UsageTracker].
///
/// These strings are written into Firestore, so renaming one loses its
/// history. Add rather than rename.
///
/// Read by OneLabs' Bhajan silo — src/lib/bhajanFeatures.ts holds the same
/// list with a label and a group for each key, and the Feature usage page
/// is built from it. A key added here without being added there still
/// shows up, under its raw name.
///
/// What is counted is deliberately shallow: that a search happened, not
/// what was typed; that a bookmark was added, not which. The app is a
/// devotional one and what somebody saves or searches for is nobody's
/// business — a count tells us whether a feature earns its place, which is
/// the only thing this is for.
///
/// The one exception is which bhajan was read, and it is an exception only
/// because it is not kept per person: [UsageTracker.trackBhajanRead] adds
/// to a counter on the bhajan itself, with no uid anywhere near it. See
/// the class comment there. [bhajanOpen] below still counts opens of the
/// reader screen as a feature, which is a different number and a smaller
/// one — a read needs the reader to stay put for a few seconds.
class BhajanFeatures {
  BhajanFeatures._();

  static const appOpen = 'app_open';
  static const bhajanOpen = 'bhajan_open';
  static const search = 'search';
  static const categoryBrowse = 'category_browse';
  static const bookmarkAdd = 'bookmark_add';
  static const bookmarksOpen = 'bookmarks_open';
  static const gitaOpen = 'gita_open';

  /// Opened one chapter of the Gita, and opened a single verse in full.
  ///
  /// Separate from [gitaOpen]: that one only says somebody landed on the
  /// chapter list. These two say they went looking for a particular verse
  /// and then read it, which is the behaviour the explainable verse screen
  /// was built for — and the only way to tell whether it earned its place.
  static const gitaChapterOpen = 'gita_chapter_open';
  static const gitaVerseOpen = 'gita_verse_open';
  static const gitaVerseShare = 'gita_verse_share';

  /// Opened गृह पूजा, and opened one puja's full vidhi.
  static const pujaOpen = 'puja_open';
  static const pujaVidhiOpen = 'puja_vidhi_open';

  /// Played any of a vidhi aloud, and fetched a whole puja for offline.
  ///
  /// Counted separately because they answer different questions. The first
  /// says whether a vidhi is followed by ear at all — the thing the audio
  /// was built for, and the only way to find out whether it was worth it.
  /// The second says whether people prepare before the puja or reach for
  /// the audio mid-ritual, which decides whether the download prompt
  /// belongs on the list screen instead.
  static const pujaListen = 'puja_listen';
  static const pujaAudioDownload = 'puja_audio_download';

  /// Opened मन्त्र सङ्ग्रह, and opened one mantra in full.
  ///
  /// These twelve used to be one bhajan nobody could reach a single mantra
  /// inside of, so there is no prior number to compare against — the first
  /// thing [mantraDetailOpen] will tell us is whether people open
  /// individual mantras at all, or only ever read the list.
  static const mantraOpen = 'mantra_open';
  static const mantraDetailOpen = 'mantra_detail_open';

  /// Opened श्लोक सङ्ग्रह, and opened one shlok in full.
  ///
  /// These 345 Sanskrit stotra were filed inside the bhajan corpus until
  /// they got their own collection, so every one of their opens counted as
  /// [bhajanOpen] and neither number meant anything on its own. From here
  /// the two are separable: [bhajanOpen] is a Nepali bhajan being sung from
  /// and [shlokOpen] is a stotra being recited, which are different enough
  /// activities that one answer should not stand for both.
  static const shlokOpen = 'shlok_open';
  static const shlokDetailOpen = 'shlok_detail_open';

  /// Started the recitation video on a mantra page.
  ///
  /// A mantra is read once and then said from memory, so the question the
  /// video answers is narrower than on a bhajan page: does somebody who
  /// cannot read Devanagari use this to learn how the words sound? Against
  /// [mantraDetailOpen] this says what share of readers press play at all,
  /// which decides whether the remaining mantras are worth finding
  /// recordings for.
  static const mantraVideoPlay = 'mantra_video_play';

  /// Opened the suggest-a-correction sheet from inside a vidhi.
  ///
  /// Worth counting separately from the reports themselves: the gap
  /// between how many opened this and how many sent something says
  /// whether the sheet is asking for too much.
  static const pujaSuggest = 'puja_suggest';

  /// Opened the suggest-a-correction sheet on a bhajan.
  ///
  /// The bhajan corpus is 433 entries, 78 of them typed by hand from
  /// printed collections and 345 imported from Wikisource — a wrong line
  /// is likelier here than anywhere else in the app, and a reader who
  /// knows the song is the only one who will ever notice.
  static const bhajanSuggest = 'bhajan_suggest';

  static const share = 'share';
  static const youtubePlay = 'youtube_play';
  static const settingsOpen = 'settings_open';

  /// Home dashboard tiles. New keys rather than renames: the home screen
  /// used to BE the bhajan list, so `bhajan_open` already means something
  /// else and renaming anything here would lose its history.
  static const homeTileBhajans = 'home_tile_bhajans';
  static const homeTileGita = 'home_tile_gita';
  static const homeTileMandali = 'home_tile_mandali';

  /// Tapped a module that does not exist yet. Worth counting on its own:
  /// it is the only read we get on which of the planned modules people
  /// actually want, before any of them is built.
  static const homeTileSoon = 'home_tile_soon';

  // Mandali
  static const mandaliOpen = 'mandali_open';
  static const mandaliCreate = 'mandali_create';
  static const mandaliJoin = 'mandali_join';
  static const mandaliSessionAdd = 'mandali_session_add';
  static const mandaliRsvp = 'mandali_rsvp';

  /// Every key, so the panel can show a feature with no uses yet rather
  /// than silently omitting it.
  static const all = <String>[
    appOpen,
    bhajanOpen,
    search,
    categoryBrowse,
    bookmarkAdd,
    bookmarksOpen,
    gitaOpen,
    pujaOpen,
    pujaVidhiOpen,
    pujaListen,
    pujaAudioDownload,
    pujaSuggest,
    mantraOpen,
    mantraDetailOpen,
    mantraVideoPlay,
    shlokOpen,
    shlokDetailOpen,
    bhajanSuggest,
    gitaChapterOpen,
    gitaVerseOpen,
    gitaVerseShare,
    share,
    youtubePlay,
    settingsOpen,
    homeTileBhajans,
    homeTileGita,
    homeTileMandali,
    homeTileSoon,
    mandaliOpen,
    mandaliCreate,
    mandaliJoin,
    mandaliSessionAdd,
    mandaliRsvp,
  ];
}
