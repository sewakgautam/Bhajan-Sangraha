import 'package:hive_flutter/hive_flutter.dart';

import '../models/bhajan.dart';
import '../models/bookmark.dart';
import '../models/category.dart';
import '../models/gita_quote.dart';
import '../models/puja.dart';

class HiveService {
  HiveService._();
  static final HiveService instance = HiveService._();

  static const String bhajansBoxName = 'bhajans';
  static const String metaBoxName = 'meta';
  static const String bookmarksBoxName = 'bookmarks';

  late Box<Bhajan> _bhajansBox;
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
    _bhajansBox = await _openBoxResilient<Bhajan>(bhajansBoxName);
    _metaBox = await _openBoxResilient(metaBoxName);
    _bookmarksBox = await _openBoxResilient<Bookmark>(bookmarksBoxName);
    // init() runs again in tests against a fresh directory, so anything
    // cached from a previous box must go.
    _invalidateBhajanCache();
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

  Future<void> upsertBhajans(List<Bhajan> bhajans) async {
    await _bhajansBox.putAll({for (final b in bhajans) b.id: b});
    _invalidateBhajanCache();
  }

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
}
