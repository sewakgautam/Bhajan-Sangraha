import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import 'hive_service.dart';
import 'identity_transfer.dart';
import 'mandali_cache.dart';
import 'mandali_service.dart';
import 'my_mandalis.dart';

/// A mandali this phone has asked to join.
class PendingJoin {
  const PendingJoin({
    required this.id,
    required this.name,
    this.declined = false,
  });

  final String id;

  /// The mandali's name when it was asked.
  final String name;

  /// Answered with a no. Kept until the person has seen it and put it away.
  final bool declined;
}

/// The mandalis this device has asked to join and is not in yet.
///
/// Kept per uid for the same reason as [MyMandalis], and next to it rather
/// than inside it: everything in that list gets a programme and reminders,
/// and somebody who is only waiting may not read either.
class JoinRequests {
  JoinRequests._();
  static final JoinRequests instance = JoinRequests._();

  Box get _box => HiveService.instance.metaBox;

  static String _key(String uid) => 'mandali.requests.$uid';

  /// What the server says about this person and one mandali. Injectable so
  /// the bookkeeping can be tested without Firebase.
  Future<MandaliStanding> Function(String id) standing = (id) =>
      MandaliService.instance.standing(id);

  List<PendingJoin> get all {
    final uid = MyMandalis.instance.uidProvider();
    if (uid == null) return const [];
    final raw = _box.get(_key(uid));
    if (raw is! List) return const [];
    return [
      for (final m in raw.whereType<Map>())
        if (m['id'] is String)
          PendingJoin(
            id: m['id'] as String,
            name: (m['name'] as String?) ?? '',
            declined: m['declined'] == true,
          ),
    ];
  }

  bool isWaiting(String id) => all.any((p) => p.id == id && !p.declined);

  Future<void> _save(List<PendingJoin> list) async {
    final uid = MyMandalis.instance.uidProvider();
    if (uid == null) return;
    await _box.put(_key(uid), [
      for (final p in list)
        {'id': p.id, 'name': p.name, 'declined': p.declined},
    ]);
  }

  /// Puts [p] in the list, in place of what was there for the same mandali.
  Future<void> put(PendingJoin p) => _save([
    for (final other in all)
      if (other.id != p.id) other,
    p,
  ]);

  Future<void> remove(String id) => _save([
    for (final p in all)
      if (p.id != id) p,
  ]);

  Future<void> forgetAccount(String uid) => _box.delete(_key(uid));

  Future<List<PendingJoin>>? _running;

  /// Asks the server what became of every request, and whether this person
  /// is still in the mandalis the phone lists. Returns the ones they have
  /// been added to since.
  ///
  /// Nothing changes on a doubt: without a clear answer from the server a
  /// request goes on waiting and a mandali stays in the list.
  Future<List<PendingJoin>> reconcile() =>
      _running ??= _reconcile().whenComplete(() => _running = null);

  Future<List<PendingJoin>> _reconcile() async {
    // Everything is still under the old identity until this has gone through,
    // which would read as having been thrown out of every group.
    if (IdentityTransfer.instance.hasPending) return const [];
    final uid = MyMandalis.instance.uidProvider();
    if (uid == null) return const [];

    final waiting = [
      for (final p in all)
        if (!p.declined) p,
    ];
    final joined = MyMandalis.instance.ids;
    final ids = {for (final p in waiting) p.id, ...joined}.toList();
    final answers = Map.fromIterables(
      ids,
      await Future.wait(ids.map(_standingOrNull)),
    );
    // Signed in or out meanwhile: these answers are about somebody else.
    if (MyMandalis.instance.uidProvider() != uid) return const [];

    final added = <PendingJoin>[];
    for (final p in waiting) {
      switch (answers[p.id]) {
        case MandaliStanding.member:
          await MyMandalis.instance.add(p.id);
          await remove(p.id);
          added.add(p);
        case MandaliStanding.none:
          // Taken back on this phone while the question was out.
          if (!isWaiting(p.id)) continue;
          await put(PendingJoin(id: p.id, name: p.name, declined: true));
        case MandaliStanding.waiting || null:
          break;
      }
    }
    for (final id in joined) {
      if (answers[id] != MandaliStanding.none) continue;
      await MyMandalis.instance.remove(id);
      await MandaliCache.instance.forget(id);
    }
    return added;
  }

  Future<MandaliStanding?> _standingOrNull(String id) async {
    try {
      return await standing(id);
    } catch (e) {
      debugPrint('[JoinRequests] no answer about a mandali: $e');
      return null;
    }
  }

  // ------------------------------------------- the representative's side

  static String _seenKey(String id) => 'mandali.requests_seen.$id';

  /// Notes who is waiting in [id], and says how many had not been noted.
  Future<int> markSeen(String id, List<String> uids) async {
    final raw = _box.get(_seenKey(id));
    final before = raw is List ? raw.toSet() : const <Object?>{};
    if (uids.isEmpty) {
      if (raw != null) await _box.delete(_seenKey(id));
      return 0;
    }
    await _box.put(_seenKey(id), uids);
    return uids.where((u) => !before.contains(u)).length;
  }
}
