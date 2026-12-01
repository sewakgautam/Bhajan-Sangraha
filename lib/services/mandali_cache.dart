import 'package:hive/hive.dart';

import '../models/mandali.dart';
import 'hive_service.dart';

/// The last known state of every mandali this device belongs to, on disk.
///
/// Why this exists even though Firestore keeps its own offline cache: the
/// Firestore cache only answers once the SDK has started, resolved auth and
/// decided it cannot reach the network, and a `get()` with no connection can
/// sit for seconds before giving up. That is the lag — the mandali screens
/// painted a spinner and waited.
///
/// Reading Hive is synchronous and local, so the screens can draw the real
/// programme on the first frame and let the network correct it afterwards.
/// Offline, that first frame is the only frame, and it is still right.
///
/// Stored as plain maps in the existing meta box rather than through a
/// generated adapter — see [Mandali.fromMap] for why.
class MandaliCache {
  MandaliCache._();
  static final MandaliCache instance = MandaliCache._();

  Box get _box => HiveService.instance.metaBox;

  static const _prefix = 'mandali.cache';
  String _mandaliKey(String id) => '$_prefix.m.$id';
  String _membersKey(String id) => '$_prefix.mem.$id';
  String _sessionsKey(String id) => '$_prefix.ses.$id';
  String _stampKey(String id) => '$_prefix.at.$id';

  // ------------------------------------------------------------- reading

  Mandali? mandali(String id) {
    final raw = _box.get(_mandaliKey(id));
    if (raw is! Map) return null;
    try {
      return Mandali.fromMap(raw);
    } catch (_) {
      // A shape written by an older build is not worth crashing over; the
      // network copy will overwrite it in a moment.
      return null;
    }
  }

  List<MandaliMember>? members(String id) {
    final raw = _box.get(_membersKey(id));
    if (raw is! List) return null;
    try {
      return raw.whereType<Map>().map(MandaliMember.fromMap).toList();
    } catch (_) {
      return null;
    }
  }

  List<MandaliSession>? sessions(String id) {
    final raw = _box.get(_sessionsKey(id));
    if (raw is! List) return null;
    try {
      return raw.whereType<Map>().map(MandaliSession.fromMap).toList();
    } catch (_) {
      return null;
    }
  }

  /// When this mandali was last written from the network, for an
  /// "as of ..." line when the device is offline.
  DateTime? freshAt(String id) {
    final ms = _box.get(_stampKey(id));
    return ms is int ? DateTime.fromMillisecondsSinceEpoch(ms) : null;
  }

  /// Every cached mandali the device still belongs to, in the order the ids
  /// are given, so the home screen can render before any network call.
  List<Mandali> many(Iterable<String> ids) {
    final out = <Mandali>[];
    for (final id in ids) {
      final m = mandali(id);
      if (m != null) out.add(m);
    }
    out.sort((a, b) => a.name.compareTo(b.name));
    return out;
  }

  // ------------------------------------------------------------- writing

  Future<void> saveMandali(Mandali m) async {
    await _box.put(_mandaliKey(m.id), m.toMap());
    await _touch(m.id);
  }

  Future<void> saveMembers(String id, List<MandaliMember> list) async {
    await _box.put(_membersKey(id), [for (final m in list) m.toMap()]);
    await _touch(id);
  }

  Future<void> saveSessions(String id, List<MandaliSession> list) async {
    await _box.put(_sessionsKey(id), [for (final s in list) s.toMap()]);
    await _touch(id);
  }

  Future<void> _touch(String id) =>
      _box.put(_stampKey(id), DateTime.now().millisecondsSinceEpoch);

  /// Drops everything held for one mandali. Called on leaving, so a device
  /// that rejoins later does not show a stale programme from before.
  Future<void> forget(String id) async {
    await _box.delete(_mandaliKey(id));
    await _box.delete(_membersKey(id));
    await _box.delete(_sessionsKey(id));
    await _box.delete(_stampKey(id));
  }

  /// Removes anything cached for a mandali the device is no longer in, so
  /// the box does not grow forever.
  Future<void> pruneTo(Iterable<String> keepIds) async {
    final keep = keepIds.toSet();
    final stale = <dynamic>[];
    for (final key in _box.keys) {
      final k = key.toString();
      if (!k.startsWith(_prefix)) continue;
      final id = k.split('.').last;
      if (!keep.contains(id)) stale.add(key);
    }
    if (stale.isNotEmpty) await _box.deleteAll(stale);
  }
}
