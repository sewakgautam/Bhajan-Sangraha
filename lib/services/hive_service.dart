import 'package:hive_flutter/hive_flutter.dart';

import '../models/bhajan.dart';
import '../models/bookmark.dart';
import '../models/category.dart';
import '../models/gita_quote.dart';
import '../models/mantra.dart';
import '../models/puja.dart';
import '../models/shlok.dart';

class HiveService {
  HiveService._();
  static final HiveService instance = HiveService._();

  static const String bhajansBoxName = 'bhajans';
  static const String shloksBoxName = 'shloks';
  static const String metaBoxName = 'meta';
  static const String bookmarksBoxName = 'bookmarks';

  late Box<Bhajan> _bhajansBox;
  late Box<Shlok> _shloksBox;
  late Box _metaBox;
  late Box<Bookmark> _bookmarksBox;

  Box get metaBox => _metaBox;
  Box<Bookmark> get bookmarksBox => _bookmarksBox;

  /// [testPath], when provided, initializes Hive against a plain directory
  /// instead of going through Hive.initFlutter()'s path_provider platform
  /// channel — lets tests run against the real HiveService/BookmarkService
  /// code path without mocking platform channels.
  Future<void> init({String? testPath}) async {
    if (testPath != null) {
      Hive.init(testPath);
    } else {
      await Hive.initFlutter();
    }
    if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(BhajanAdapter());
    if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(CategoryAdapter());
    if (!Hive.isAdapterRegistered(2)) Hive.registerAdapter(BookmarkAdapter());
    if (!Hive.isAdapterRegistered(3)) Hive.registerAdapter(GitaQuoteAdapter());
    if (!Hive.isAdapterRegistered(4)) Hive.registerAdapter(PujaAdapter());
    if (!Hive.isAdapterRegistered(5)) Hive.registerAdapter(MantraAdapter());
    if (!Hive.isAdapterRegistered(6)) Hive.registerAdapter(ShlokAdapter());
    _bhajansBox = await _openBoxResilient<Bhajan>(bhajansBoxName);
    // Its own box rather than a key in the meta box, which holds whole
    // lists as one blob: 345 shloks is the bulk of the corpus and has to be
    // written a page at a time as it downloads.
    _shloksBox = await _openBoxResilient<Shlok>(shloksBoxName);
    _metaBox = await _openBoxResilient(metaBoxName);
    _bookmarksBox = await _openBoxResilient<Bookmark>(bookmarksBoxName);
    // init() runs again in tests against a fresh directory, so anything
    // cached from a previous box must go.
    _invalidateBhajanCache();
    _invalidateShlokCache();
    _invalidateCategoryCache();
  }

  /// Opens [name], recreating it from scratch if the on-disk box can't be
  /// read — e.g. left in a bad state by the OS killing the app mid-write, or
  /// incompatible with the current Hive adapters after a model field change.
  /// Bhajans/categories/festivals resync from the server either way; the
  /// only real risk is losing local-only bookmarks, which is still far
  /// better than every screen depending on Hive crashing on startup forever.
  Future<Box<T>> _openBoxResilient<T>(String name) async {
    try {
      return await Hive.openBox<T>(name);
    } catch (_) {
      await Hive.deleteBoxFromDisk(name);
      return Hive.openBox<T>(name);
    }
  }

  bool get hasBhajans => _bhajansBox.isNotEmpty;

  // Derived views of the corpus, held until something writes to it.
  //
  // These used to be rebuilt on every call, and the callers are screen
  // getters read during build: the home screen copied all of the bhajans
  // out of Hive and sorted them once per frame, and its category label
  // lookup — called from inside the list's itemBuilder — re-read and
  // re-sorted the categories for every row drawn during a scroll. At 78
  // bhajans that was merely wasteful; at 423 it is visible.
  List<Bhajan>? _sortedBhajans;
  Map<String, Bhajan>? _bhajansById;
  List<Category>? _sortedCategories;
  Map<String, Category>? _categoriesById;

  void _invalidateBhajanCache() {
    _sortedBhajans = null;
    _bhajansById = null;
  }

  void _invalidateCategoryCache() {
    _sortedCategories = null;
    _categoriesById = null;
  }

  /// Every bhajan, in a fresh list. Prefer [bhajansByNumber] when the order
  /// is wanted, which is almost always.
  List<Bhajan> getAllBhajans() => _bhajansBox.values.toList();

  /// Every bhajan ordered by number, computed once per corpus change.
  ///
  /// The returned list is unmodifiable: callers used to write
  /// `getAllBhajans()..sort(...)`, and handing out a sortable reference to a
  /// cached list invites one of them to reorder everyone else's copy.
  List<Bhajan> bhajansByNumber() {
    return _sortedBhajans ??= List.unmodifiable(
      _bhajansBox.values.toList()..sort((a, b) => a.number.compareTo(b.number)),
    );
  }

  /// Bhajans keyed by id. The bookmarks screen built this map from scratch
  /// on every frame.
  Map<String, Bhajan> bhajansById() {
    return _bhajansById ??= Map.unmodifiable({
      for (final b in _bhajansBox.values) b.id: b,
    });
  }

  /// The marker on a document that belongs to the `shloks` collection
  /// rather than this one. See [purgeMigratedShloksIfNeeded].
  static const _shlokCategory = 'shlok';

  /// Saves bhajans, refusing anything that is really a shlok.
  ///
  /// The filter is not belt-and-braces, it closes a window. Between the
  /// migration's copy phase and its delete phase BOTH collections hold the
  /// 345 Sanskrit stotra, deliberately — that is what lets app builds from
  /// before the split keep working while the update rolls out. The cost is
  /// that during that window the server will happily serve those documents
  /// as bhajans to a build that also fetches `shloks`, and then they exist
  /// twice on the device: once in the bhajan library and once under श्लोक.
  ///
  /// [purgeMigratedShloksIfNeeded] cannot cover this. It runs once at
  /// bootstrap, so on a FRESH install during the window it finds an empty
  /// box, records itself as done, and the first sync then fills that box
  /// with shlok it will never look at again.
  ///
  /// Filtering here instead makes the app's behaviour independent of which
  /// phase of the migration the server is in, so the app update and the
  /// delete can ship in either order. Dropping rather than diverting them:
  /// the `shloks` fetch is what populates [shloksBoxName], and a [Bhajan]
  /// is the wrong type to put there anyway.
  Future<void> upsertBhajans(List<Bhajan> bhajans) async {
    final sung = {
      for (final b in bhajans)
        if (b.category != _shlokCategory) b.id: b,
    };
    if (sung.isNotEmpty) await _bhajansBox.putAll(sung);
    // Unconditionally: callers treat this as "the corpus may have changed",
    // and a page that was entirely shlok still means the cache is stale.
    _invalidateBhajanCache();
  }

  /// As [upsertBhajans], for a list known to be complete: anything on the
  /// phone that is not in it has been unpublished, and goes.
  Future<void> replaceBhajans(List<Bhajan> all) async {
    if (all.isEmpty) return;
    await upsertBhajans(all);
    final keep = {for (final b in all) b.id};
    final gone = _bhajansBox.keys.where((k) => !keep.contains(k)).toList();
    if (gone.isNotEmpty) await _bhajansBox.deleteAll(gone);
    _invalidateBhajanCache();
  }

  int get bhajanCount => _bhajansBox.length;

  /// When the newest bhajan on this phone was last edited, by the server's
  /// clock. See SyncService.incrementalSync for why not the phone's.
  int get newestBhajanAt =>
      _bhajansBox.values.fold(0, (n, b) => b.updatedAt > n ? b.updatedAt : n);

  // ------------------------------------------------------------------ shloks
  //
  // Cached the same way as the bhajans above, and for the same reason: the
  // list screen groups 345 of them by deity, and doing that from scratch in
  // a build getter is work repeated every frame of a scroll.

  bool get hasShloks => _shloksBox.isNotEmpty;

  List<Shlok>? _sortedShloks;
  Map<String, Shlok>? _shloksById;

  void _invalidateShlokCache() {
    _sortedShloks = null;
    _shloksById = null;
  }

  /// Every shlok, grouped so that one deity's texts form one unbroken run,
  /// and alphabetical by title within a deity.
  ///
  /// Sorted here rather than server-side, unlike the mantras: those carry a
  /// hand-set `order` because there are twelve of them and the sequence is
  /// a judgement. Nobody is going to hand-order 345 stotra.
  List<Shlok> shloksByDeity() {
    return _sortedShloks ??= List.unmodifiable(
      _shloksBox.values.toList()..sort((a, b) {
        final byDeity = a.deity.compareTo(b.deity);
        if (byDeity != 0) return byDeity;
        return a.titleDevanagari.compareTo(b.titleDevanagari);
      }),
    );
  }

  Map<String, Shlok> shloksById() {
    return _shloksById ??= Map.unmodifiable({
      for (final s in _shloksBox.values) s.id: s,
    });
  }

  Future<void> upsertShloks(List<Shlok> shloks) async {
    await _shloksBox.putAll({for (final s in shloks) s.id: s});
    _invalidateShlokCache();
  }

  /// As [replaceBhajans].
  Future<void> replaceShloks(List<Shlok> all) async {
    if (all.isEmpty) return;
    await upsertShloks(all);
    final keep = {for (final s in all) s.id};
    final gone = _shloksBox.keys.where((k) => !keep.contains(k)).toList();
    if (gone.isNotEmpty) await _shloksBox.deleteAll(gone);
    _invalidateShlokCache();
  }

  int get shlokCount => _shloksBox.length;

  int get newestShlokAt =>
      _shloksBox.values.fold(0, (n, s) => s.updatedAt > n ? s.updatedAt : n);

  List<Category> getCategories() {
    final raw = _metaBox.get('categories') as List?;
    if (raw == null) return [];
    return raw.cast<Category>();
  }

  /// Categories in display order, computed once per change.
  List<Category> categoriesSorted() {
    return _sortedCategories ??= List.unmodifiable(
      getCategories()..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)),
    );
  }

  /// Categories keyed by id, for label lookups that would otherwise be a
  /// linear scan per list row.
  Map<String, Category> categoriesById() {
    return _categoriesById ??= Map.unmodifiable({
      for (final c in getCategories()) c.id: c,
    });
  }

  Future<void> setCategories(List<Category> categories) async {
    await _metaBox.put('categories', categories);
    _invalidateCategoryCache();
  }

  List<GitaQuote> getGitaQuotes() {
    final raw = _metaBox.get('gita_quotes') as List?;
    if (raw == null) return [];
    return raw.cast<GitaQuote>();
  }

  Future<void> setGitaQuotes(List<GitaQuote> quotes) async {
    await _metaBox.put('gita_quotes', quotes);
  }

  /// The cached pujas, in display order.
  ///
  /// Sorted on read rather than trusting the stored order: the list comes
  /// back from Hive in whatever order it went in, and a puja added by a
  /// later sync must not land in the middle of a vidhi somebody is part
  /// way through.
  List<Puja> getPujas() {
    final raw = _metaBox.get('pujas') as List?;
    if (raw == null) return [];
    return raw.cast<Puja>().toList()
      ..sort((a, b) {
        final byOrder = a.order.compareTo(b.order);
        return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
      });
  }

  Future<void> setPujas(List<Puja> pujas) async {
    await _metaBox.put('pujas', pujas);
  }

  /// The cached mantras, in display order.
  ///
  /// Sorted on read for the same reason as [getPujas]: Hive returns the
  /// list in whatever order it went in, and the list screen groups by
  /// deity off the assumption that the rows arrive in `order`. A mantra
  /// landing out of place would give its deity a second group header.
  List<Mantra> getMantras() {
    final raw = _metaBox.get('mantras') as List?;
    if (raw == null) return [];
    return raw.cast<Mantra>().toList()
      ..sort((a, b) {
        final byOrder = a.order.compareTo(b.order);
        return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
      });
  }

  Future<void> setMantras(List<Mantra> mantras) async {
    await _metaBox.put('mantras', mantras);
  }

  int? getLastSyncedAt() => _metaBox.get('last_synced_at') as int?;

  Future<void> setLastSyncedAt(int millis) async {
    await _metaBox.put('last_synced_at', millis);
  }

  String? getUserUid() => _metaBox.get('user_uid') as String?;
  String? getUserEmail() => _metaBox.get('user_email') as String?;
  String? getUserDisplayName() => _metaBox.get('user_display_name') as String?;

  Future<void> setUserSession({
    required String uid,
    String? email,
    String? displayName,
  }) async {
    await _metaBox.put('user_uid', uid);
    await _metaBox.put('user_email', email);
    await _metaBox.put('user_display_name', displayName);
  }

  Future<void> clearUserSession() async {
    await _metaBox.delete('user_uid');
    await _metaBox.delete('user_email');
    await _metaBox.delete('user_display_name');
  }

  int? getLastBookmarkSyncAt() => _metaBox.get('last_bookmark_sync_at') as int?;

  Future<void> setLastBookmarkSyncAt(int millis) async {
    await _metaBox.put('last_bookmark_sync_at', millis);
  }

  List<String> getPendingDeletes() =>
      (_metaBox.get('pending_deletes') as List?)?.cast<String>() ?? [];

  Future<void> setPendingDeletes(List<String> bhajanIds) async {
    await _metaBox.put('pending_deletes', bhajanIds);
  }

  /// Bookmark keys used to be bare bhajan IDs shared across every account on
  /// the device — one account could read and delete another's bookmarks.
  /// Keys are now namespaced as "uid:bhajanId". Old un-scoped keys can't be
  /// safely re-attributed to any one account, so this wipes them once.
  Future<void> migrateBookmarksIfNeeded() async {
    final alreadyMigrated =
        _metaBox.get('bookmarks_scoped_v1', defaultValue: false) as bool;
    if (alreadyMigrated) return;

    final unscopedKeys = _bookmarksBox.keys
        .where((k) => !k.toString().contains(':'))
        .toList();
    if (unscopedKeys.isNotEmpty) {
      await _bookmarksBox.deleteAll(unscopedKeys);
    }
    await _metaBox.put('bookmarks_scoped_v1', true);
  }

  /// Drops the Sanskrit shlok that this device cached while they were still
  /// documents in the `bhajans` collection.
  ///
  /// They live in `shloks` now and arrive in [shloksBoxName] on the next
  /// sync, but nothing would have taken the old copies out of the bhajan
  /// box: [upsertBhajans] only ever adds and updates, because an
  /// incremental sync fetches what changed and must not read "absent from
  /// this response" as "deleted". So without this, an upgrading phone keeps
  /// 345 stotra in its bhajan corpus for good — "आजको भजन" can still offer
  /// a stotra to sing, the library and search still list them, and they
  /// then exist twice on the device.
  ///
  /// Matched on `category == 'shlok'`, which is exactly what the split used
  /// to select on. A fresh install has nothing to do here: its first sync
  /// fetches the two collections already separated.
  Future<void> purgeMigratedShloksIfNeeded() async {
    final alreadyPurged =
        _metaBox.get('shloks_split_v1', defaultValue: false) as bool;
    if (alreadyPurged) return;

    final staleKeys = [
      for (final b in _bhajansBox.values)
        if (b.category == _shlokCategory) b.id,
    ];
    if (staleKeys.isNotEmpty) {
      await _bhajansBox.deleteAll(staleKeys);
      _invalidateBhajanCache();
    }
    await _metaBox.put('shloks_split_v1', true);
  }
}
