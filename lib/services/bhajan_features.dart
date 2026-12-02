/// Feature keys for [UsageTracker].
///
/// These strings are written into Firestore and read by the OneLabs panel
/// (src/lib/bhajanFeatures.ts), so renaming one loses its history. Add
/// rather than rename.
///
/// What is counted is deliberately shallow: that a bhajan was opened, not
/// WHICH bhajan; that a search happened, not what was typed. The app is a
/// devotional one and what somebody reads or searches for is nobody's
/// business — a count tells us whether a feature earns its place, which is
/// the only thing this is for.
class BhajanFeatures {
  BhajanFeatures._();

  static const appOpen = 'app_open';
  static const bhajanOpen = 'bhajan_open';
  static const search = 'search';
  static const categoryBrowse = 'category_browse';
  static const bookmarkAdd = 'bookmark_add';
  static const bookmarksOpen = 'bookmarks_open';
  static const gitaOpen = 'gita_open';
  static const share = 'share';
  static const youtubePlay = 'youtube_play';
  static const settingsOpen = 'settings_open';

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
    share,
    youtubePlay,
    settingsOpen,
    mandaliOpen,
    mandaliCreate,
    mandaliJoin,
    mandaliSessionAdd,
    mandaliRsvp,
  ];
}
