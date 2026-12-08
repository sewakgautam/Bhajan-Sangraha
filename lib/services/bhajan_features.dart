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
    pujaSuggest,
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
