import 'package:firebase_auth/firebase_auth.dart' as fb;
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
  }

  Future<void> remove(String id) async {
    final uid = _uid;
    if (uid == null) return;
    await _box.put(_key(uid), ids.where((x) => x != id).toList());
    if (_box.get(_lastKey(uid)) == id) await _box.delete(_lastKey(uid));
  }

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
