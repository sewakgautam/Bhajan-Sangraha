import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/bookmark.dart';
import 'hive_service.dart';

class BookmarkService {
  BookmarkService._();
  static final BookmarkService instance = BookmarkService._();

  CollectionReference<Map<String, dynamic>> _remoteFor(String uid) =>
      FirebaseFirestore.instance.collection('users').doc(uid).collection('bookmarks');

  /// The Hive bookmarks box is shared by every account that has ever signed
  /// in on this device, so every key must be namespaced by uid — otherwise
  /// one account can read or delete another account's bookmarks. No raw key
  /// construction outside this helper.
  String _scopedKey(String uid, String bhajanId) => '$uid:$bhajanId';

  // What a bookmark is of. A bhajan or shlok is saved under its bare document
  // id, as every bookmark was before the others could be saved; mantras, pujas
  // and verses have ids of their own that could coincide, so theirs carry the
  // kind. Builds that do not know a kind leave it out of the list and out of
  // nothing else.
  static String mantraKey(String id) => 'mantra:$id';
  static String pujaKey(String id) => 'puja:$id';
  static String gitaKey(String id) => 'gita:$id';

  /// Bookmarking requires sign-in, so bookmark state is only meaningful
  /// while signed in. Callers must check auth state before displaying it.
  bool isBookmarked(String bhajanId, {required String uid}) =>
      HiveService.instance.bookmarksBox.containsKey(_scopedKey(uid, bhajanId));

  List<Bookmark> getAll({required String uid}) {
    final box = HiveService.instance.bookmarksBox;
    final prefix = '$uid:';
    return [
      for (final key in box.keys)
        if (key.toString().startsWith(prefix)) box.get(key)!,
    ];
  }

  /// Persists a user-dragged reorder of the bookmarks list. Purely local
  /// display state — not synced remotely.
  Future<void> reorder(List<String> bhajanIdsInNewOrder, {required String uid}) async {
    final box = HiveService.instance.bookmarksBox;
    for (var i = 0; i < bhajanIdsInNewOrder.length; i++) {
      final bookmark = box.get(_scopedKey(uid, bhajanIdsInNewOrder[i]));
      if (bookmark == null || bookmark.sortOrder == i) continue;
      bookmark.sortOrder = i;
      await bookmark.save();
    }
  }

  /// Returns the resulting state — true if now bookmarked, false if removed —
  /// so callers can show the right confirmation without a second lookup.
  Future<bool> toggle(String bhajanId, {required String uid}) async {
    if (isBookmarked(bhajanId, uid: uid)) {
      await remove(bhajanId, uid: uid);
      return false;
    }
    await add(bhajanId, uid: uid);
    return true;
  }

  /// The local Hive write is all the UI needs to update instantly, so only
  /// that is awaited — the Firestore push runs in the background. Awaiting
  /// the network round-trip here was making every star tap feel laggy.
  Future<void> add(String bhajanId, {required String uid}) async {
    final box = HiveService.instance.bookmarksBox;
    final bookmark = Bookmark(
      bhajanId: bhajanId,
      bookmarkedAt: DateTime.now().millisecondsSinceEpoch,
      synced: false,
    );
    await box.put(_scopedKey(uid, bhajanId), bookmark);
    // Saved again before an earlier removal got through: that removal must
    // not go ahead now and take the new one with it.
    await _setPending(uid, _pending(uid)..remove(bhajanId));
    unawaited(_pushAdd(bhajanId, uid, bookmark));
  }

  Future<void> _pushAdd(String bhajanId, String uid, Bookmark bookmark) async {
    try {
      await _remoteFor(uid).doc(bhajanId).set({
        'bhajan_id': bhajanId,
        'bookmarked_at': FieldValue.serverTimestamp(),
      });
      bookmark.synced = true;
      await bookmark.save();
    } catch (e) {
      debugPrint('Bookmark sync failed for $bhajanId: $e');
    }
  }

  Future<void> remove(String bhajanId, {required String uid}) async {
    await _setPending(uid, {..._pending(uid), bhajanId});
    await HiveService.instance.bookmarksBox.delete(_scopedKey(uid, bhajanId));
    unawaited(_pushRemove(bhajanId, uid));
  }

  // Removals the server has not heard about, scoped to the account they were
  // made in. They were one list for the whole phone, so on a shared one the
  // next person to sign in had the same bhajans deleted from THEIR account.
  Set<String> _pending(String uid) => {
    for (final entry in HiveService.instance.getPendingDeletes())
      if (entry.startsWith('$uid:')) entry.substring(uid.length + 1),
  };

  Future<void> _setPending(String uid, Set<String> ids) =>
      HiveService.instance.setPendingDeletes([
        for (final entry in HiveService.instance.getPendingDeletes())
          if (entry.contains(':') && !entry.startsWith('$uid:')) entry,
        for (final id in ids) _scopedKey(uid, id),
      ]);

  static const _timeout = Duration(seconds: 10);

  /// Written down before it is attempted, not after it fails: offline the
  /// attempt does not fail, it waits, and closing the app meanwhile lost
  /// all trace of it. The bookmark then came back from the server.
  Future<void> _pushRemove(String bhajanId, String uid) async {
    try {
      await _remoteFor(uid).doc(bhajanId).delete();
      await _setPending(uid, _pending(uid)..remove(bhajanId));
    } catch (e) {
      debugPrint('Bookmark removal not sent for $bhajanId: $e');
    }
  }

  final Map<String, Future<void>> _reconciling = {};

  /// Makes this phone and the account agree. Runs on sign-in, on app open,
  /// on returning to the app, and whenever the phone comes back online.
  ///
  /// Changes made here go up first. Then the account's list is the truth:
  /// what is missing here is added, and what was once in the account and no
  /// longer is was removed on another phone, so it goes from this one too.
  Future<void> reconcile(String uid) =>
      _reconciling[uid] ??= _reconcile(uid).whenComplete(() {
        _reconciling.remove(uid);
      });

  Future<void> _reconcile(String uid) async {
    try {
      final remote = _remoteFor(uid);
      for (final bhajanId in _pending(uid)) {
        await remote.doc(bhajanId).delete().timeout(_timeout);
        await _setPending(uid, _pending(uid)..remove(bhajanId));
      }

      for (final bookmark in getAll(uid: uid).where((b) => !b.synced)) {
        await remote.doc(bookmark.bhajanId).set({
          'bhajan_id': bookmark.bhajanId,
          'bookmarked_at': FieldValue.serverTimestamp(),
        }).timeout(_timeout);
        bookmark.synced = true;
        // Removed while that was on its way.
        if (bookmark.isInBox) await bookmark.save();
      }

      final known = getAll(uid: uid).where((b) => b.synced).toList();
      // From the server or not at all. The cache can answer with an empty
      // list, which here would read as "everything was removed".
      final snapshot = await remote
          .get(const GetOptions(source: Source.server))
          .timeout(_timeout);
      await applyRemote(
        uid,
        known: known,
        remoteIds: {for (final doc in snapshot.docs) doc.id},
      );
      await HiveService.instance
          .setLastBookmarkSyncAt(DateTime.now().millisecondsSinceEpoch);
    } catch (e) {
      // Offline, usually. Whatever was not sent is still marked as such and
      // goes next time; carrying on would only wait out one timeout after
      // another.
      debugPrint('Bookmarks not synced: $e');
    }
  }

  /// [known] is what this phone held as synced BEFORE asking, so that a
  /// bookmark added while the answer was on its way is not taken for one
  /// that was removed elsewhere.
  @visibleForTesting
  Future<void> applyRemote(
    String uid, {
    required List<Bookmark> known,
    required Set<String> remoteIds,
  }) async {
    final box = HiveService.instance.bookmarksBox;
    for (final bookmark in known) {
      if (remoteIds.contains(bookmark.bhajanId)) continue;
      // Still the same one, not taken off and saved again since.
      if (bookmark.isInBox) await bookmark.delete();
    }
    final removedHere = _pending(uid);
    for (final id in remoteIds) {
      final key = _scopedKey(uid, id);
      if (box.containsKey(key) || removedHere.contains(id)) continue;
      await box.put(
        key,
        Bookmark(
          bhajanId: id,
          bookmarkedAt: DateTime.now().millisecondsSinceEpoch,
          synced: true,
        ),
      );
    }
  }

  /// Takes a deleted account's bookmarks off this phone.
  Future<void> forgetAccount(String uid) async {
    final box = HiveService.instance.bookmarksBox;
    await box.deleteAll([
      for (final key in box.keys)
        if (key.toString().startsWith('$uid:')) key,
    ]);
    await _setPending(uid, const {});
  }

  /// BookmarkService holds no in-memory bookmark cache — every read goes
  /// straight to the Hive box — so this is a no-op today. It exists so the
  /// sign-out flow has a guaranteed hook to clear state if a cache is ever
  /// added later.
  void clearInMemoryCache() {}
}
