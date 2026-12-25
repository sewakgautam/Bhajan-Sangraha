import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import 'hive_service.dart';

/// The mandali codes this device has joined, kept locally and per account.
///
/// Membership itself lives in Firestore, but there is no way to ask "which
/// groups is this uid in" without a collection-group query and an index. The
/// device already knows which ones it joined, so it simply remembers them.
///
/// Scoped by uid, for the same reason bookmarks are. The list used to be one
/// device-wide key, so signing out left the mandali sitting on screen — and
/// it was not merely cosmetic: membership is keyed to the uid, so after
/// signing out the device would be showing a group whose member row belonged
/// to someone it was no longer signed in as. Opening it gave a list the user
/// could not edit and, for a representative, buttons that failed.
///
/// Scoping also means the list comes back on signing in again, which simply
/// clearing it would not. Linking an anonymous account to Google keeps the
/// uid (see AuthService), so upgrading an account does not lose the list.
///
/// For an account, the list is also mirrored to `users/{uid}.mandalis` and
/// merged back on sign-in. Hive alone only answers "which groups did THIS
/// PHONE join", so a representative whose phone was lost, broken or replaced
/// still held admin rights in Firestore — their uid is still in `admins` —
/// but had no way to reach the group: there is no query for "mandalis
/// containing this uid", so the code itself was the only way back in and it
/// lived on the phone that was gone. The mirror is what makes
/// "sign in again and your mandali is there" true, and it is the reason
/// MandaliCreateScreen asks for an account before it will create one.
class MyMandalis {
  MyMandalis._();
  static final MyMandalis instance = MyMandalis._();

  /// The pre-scoping keys. Read once, to carry an existing install over.
  static const _legacyKey = 'mandali.joined';
  static const _legacyLastKey = 'mandali.last';
  static const _migratedKey = 'mandali.scoped.v1';

  Box get _box => HiveService.instance.metaBox;

  /// Where the current uid comes from.
  ///
  /// Injectable so the scoping can be tested without Firebase: getting this
  /// wrong shows one account another account's mandalis, which is the kind
  /// of thing that needs a test rather than a careful read.
  String? Function() uidProvider = () =>
      fb.FirebaseAuth.instance.currentUser?.uid;

  String? get _uid => uidProvider();

  String? _key(String? uid) => uid == null ? null : 'mandali.joined.$uid';
  String? _lastKey(String? uid) => uid == null ? null : 'mandali.last.$uid';

  // ------------------------------------------------- the account's copy
  //
  // Injectable so the merge can be tested without Firebase: getting it
  // wrong either drops a group the account is in or resurrects one the
  // person deliberately left, and neither is visible from a careful read.

  /// Reads the ids this account carries, newest write wins.
  Future<List<String>> Function(String uid) readAccountList = _readRemote;

  /// Replaces the ids this account carries.
  Future<void> Function(String uid, List<String> ids) writeAccountList =
      _writeRemote;

  static DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      FirebaseFirestore.instance.collection('users').doc(uid);

  static Future<List<String>> _readRemote(String uid) async {
    final snap = await _userDoc(uid).get();
    final raw = snap.data()?['mandalis'];
    return raw is List ? raw.whereType<String>().toList() : const <String>[];
  }

  /// `merge`, because this document also holds the synced font size.
  static Future<void> _writeRemote(String uid, List<String> ids) =>
      _userDoc(uid).set({'mandalis': ids}, SetOptions(merge: true));

  /// Mirrors [ids] onto the account, never blocking the caller and never
  /// failing it.
  ///
  /// A mandali that did not reach the account is no worse off than before
  /// this existed — it is still in Hive on this phone — so an offline push
  /// is logged and dropped rather than surfaced. The next add, removal or
  /// sign-in writes the whole list again, which repairs it.
  Future<void> _pushToAccount(String uid, List<String> ids) async {
    try {
      await writeAccountList(uid, ids);
    } catch (e) {
      debugPrint('[MyMandalis] could not mirror the list to the account: $e');
    }
  }

  /// Runs on sign-in: brings back the groups this account is in, including
  /// on a phone that has never seen them.
  ///
  /// A union in both directions, not a replacement either way. Replacing the
  /// local list would drop a group joined on this phone while signed out of
  /// the network, and replacing the account's would drop every group joined
  /// on the person's other phone. The cost of a union is that leaving a
  /// mandali on one device can be undone by signing in on a second device
  /// that still has it listed; that is the right way round, because the
  /// group reappearing in a list is a nuisance and a representative losing
  /// the only route back to their mandali is not.
  Future<void> syncWithAccount(String uid) async {
    final List<String> remote;
    try {
      remote = await readAccountList(uid);
    } catch (e) {
      debugPrint('[MyMandalis] could not read the account\'s list: $e');
      return;
    }

    _migrateIfNeeded(uid);
    final local = List<String>.from(
      _box.get(_key(uid), defaultValue: const <String>[]) as List,
    );
    final merged = [...local, ...remote.where((id) => !local.contains(id))];

    // merged is a superset of both, so equal lengths means equal sets and
    // there is nothing to write on that side.
    if (merged.length != local.length) {
      await _box.put(_key(uid), merged);
      if (_box.get(_lastKey(uid)) == null) {
        await _box.put(_lastKey(uid), merged.first);
      }
    }
    if (merged.length != remote.length) {
      await _pushToAccount(uid, merged);
    }
  }

  /// Moves a pre-scoping list onto the uid in use the first time one is
  /// available. Whoever is signed in now is overwhelmingly likely to be the
  /// person who joined, and the alternative is that every existing user
  /// opens the app to an empty Mandali tab.
  void _migrateIfNeeded(String uid) {
    if (_box.get(_migratedKey, defaultValue: false) as bool) return;
    final legacy = _box.get(_legacyKey);
    if (legacy is List && legacy.isNotEmpty) {
      _box.put(_key(uid), List<String>.from(legacy));
      final last = _box.get(_legacyLastKey);
      if (last is String) _box.put(_lastKey(uid), last);
    }
    _box.put(_migratedKey, true);
    _box.delete(_legacyKey);
    _box.delete(_legacyLastKey);
  }

  List<String> get ids {
    final uid = _uid;
    if (uid == null) return const [];
    _migrateIfNeeded(uid);
    final raw = _box.get(_key(uid), defaultValue: const <String>[]) as List;
    return List<String>.from(raw);
  }

  bool has(String id) => ids.contains(id);

  Future<void> add(String id) async {
    final uid = _uid;
    if (uid == null) return;
    _migrateIfNeeded(uid);
    final current = ids;
    if (!current.contains(id)) {
      await _box.put(_key(uid), [...current, id]);
    }
    await _box.put(_lastKey(uid), id);
    unawaited(_pushToAccount(uid, ids));
  }

  Future<void> remove(String id) async {
    final uid = _uid;
    if (uid == null) return;
    await _box.put(_key(uid), ids.where((x) => x != id).toList());
    if (_box.get(_lastKey(uid)) == id) await _box.delete(_lastKey(uid));
    unawaited(_pushToAccount(uid, ids));
  }

  /// Takes a deleted account's list off this phone, without telling the
  /// account: there is none.
  Future<void> forgetAccount(String uid) =>
      _box.deleteAll([_key(uid), _lastKey(uid)]);

  /// The group to open first, so a representative who uses one mandali every
  /// week does not pick it from a list each time.
  String? get last {
    final uid = _uid;
    if (uid == null) return null;
    final v = _box.get(_lastKey(uid)) as String?;
    return (v != null && ids.contains(v))
        ? v
        : (ids.isEmpty ? null : ids.first);
  }
}
