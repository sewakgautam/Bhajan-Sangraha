import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;

import '../models/mandali.dart';
import 'mandali_cache.dart';
import 'mandali_changes.dart';
import 'mandali_reminder_service.dart';

/// Create, join and run a mandali.
///
/// Every call needs a uid, so [ensureSignedIn] signs the device in
/// anonymously when nobody has used Google. That is not about identity — it
/// gives the device a stable uid, which is what lets the security rules
/// confine someone to editing their own row.
class MandaliService {
  MandaliService._();
  static final MandaliService instance = MandaliService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final fb.FirebaseAuth _auth = fb.FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('mandalis');

  String? get uid => _auth.currentUser?.uid;

  /// A name to offer when someone joins — their Google name if they signed
  /// in, otherwise nothing.
  ///
  /// Only ever a starting point. The name on the account is the name on the
  /// ID, and a mandali list is read by neighbours: Devi Kumari on paper is
  /// Kumari Kanxi in the village, and the list has to say the one people
  /// recognise. So this is prefilled and fully editable, never imposed.
  String? get suggestedName {
    final n = _auth.currentUser?.displayName?.trim();
    return (n != null && n.isNotEmpty) ? n : null;
  }

  /// Codes are read aloud and typed by hand, so the alphabet leaves out the
  /// pairs people confuse: O/0, I/1, L. 8 characters of the remaining 32
  /// gives about 1.1e12 combinations, far beyond guessing.
  static const _alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  static final _rng = Random.secure();

  static String newCode() =>
      List.generate(8, (_) => _alphabet[_rng.nextInt(_alphabet.length)]).join();

  Future<String> ensureSignedIn() async {
    final existing = _auth.currentUser;
    if (existing != null) return existing.uid;
    final cred = await _auth.signInAnonymously();
    return cred.user!.uid;
  }

  // ------------------------------------------------------------ reading
  //
  // Every read here is cache-first: the Hive copy is emitted on the first
  // frame, then Firestore's own stream takes over and writes through. The
  // screens therefore draw the real programme immediately instead of a
  // spinner, and keep working with no connection at all.

  /// Emits [cached] at once if there is one, then everything [live] produces,
  /// saving each as it arrives.
  ///
  /// A failing live stream does not clear the screen. Offline, or when the
  /// rules refuse a read, the cached copy is the best thing available and
  /// throwing away a correct timetable to show an error helps nobody.
  static Stream<T> _cacheFirst<T>(
    T? cached,
    Stream<T> live,
    Future<void> Function(T) save,
  ) async* {
    if (cached != null) yield cached;
    await for (final value in live.handleError((_) {})) {
      await save(value);
      yield value;
    }
  }

  Stream<Mandali?> watch(String id) => _cacheFirst<Mandali?>(
    MandaliCache.instance.mandali(id),
    _col.doc(id).snapshots().map((d) => d.exists ? Mandali.fromDoc(d) : null),
    (m) async {
      if (m != null) await MandaliCache.instance.saveMandali(m);
    },
  );

  /// One mandali, preferring the network but falling back to the cache.
  ///
  /// [cacheOnly] skips the network entirely, for callers that must not block
  /// — the join flow uses it to hand the next screen something to draw.
  Future<Mandali?> fetch(String id, {bool cacheOnly = false}) async =>
      (await fetchTracked(id, cacheOnly: cacheOnly)).mandali;

  /// As [fetch], but says whether the answer came off the disk.
  ///
  /// The caller cannot otherwise tell: a cache fallback returns a perfectly
  /// good Mandali, so a screen checking only for nulls concludes everything
  /// is current and never tells the user they are looking at saved data.
  Future<({Mandali? mandali, bool fromCache})> fetchTracked(
    String id, {
    bool cacheOnly = false,
  }) async {
    if (cacheOnly) {
      return (mandali: MandaliCache.instance.mandali(id), fromCache: true);
    }
    try {
      final d = await _col.doc(id).get();
      if (!d.exists) return (mandali: null, fromCache: false);
      final m = Mandali.fromDoc(d);
      await MandaliCache.instance.saveMandali(m);
      return (mandali: m, fromCache: false);
    } catch (_) {
      return (mandali: MandaliCache.instance.mandali(id), fromCache: true);
    }
  }

  /// Members in rotation order. Firestore cannot order by a field some docs
  /// lack, so ordering happens here: anyone without a position (random mode,
  /// or a new joiner the admin has not placed yet) sorts to the end by name.
  static int _byRotation(MandaliMember a, MandaliMember b) {
    final ap = a.position, bp = b.position;
    if (ap != null && bp != null) return ap.compareTo(bp);
    if (ap != null) return -1;
    if (bp != null) return 1;
    return a.name.compareTo(b.name);
  }

  Stream<List<MandaliMember>> watchMembers(String id) {
    final cached = MandaliCache.instance.members(id);
    if (cached != null) cached.sort(_byRotation);
    return _cacheFirst<List<MandaliMember>>(
      cached,
      _col.doc(id).collection('members').snapshots().map((s) {
        final list = s.docs.map(MandaliMember.fromDoc).toList();
        list.sort(_byRotation);
        return list;
      }),
      (list) => MandaliCache.instance.saveMembers(id, list),
    );
  }

  Stream<List<MandaliSession>> watchSessions(String id, {int limit = 20}) =>
      _cacheFirst<List<MandaliSession>>(
        MandaliCache.instance.sessions(id),
        _col
            .doc(id)
            .collection('sessions')
            .orderBy('scheduledAt')
            .limit(limit)
            .snapshots()
            .map((s) => s.docs.map(MandaliSession.fromDoc).toList()),
        (list) => MandaliCache.instance.saveSessions(id, list),
      );

  /// Sessions once, from the server.
  ///
  /// Not `watchSessions(id).first`: that stream is cache-first, so `.first`
  /// hands back the copy already on disk. The reminder sync needs what the
  /// representative actually changed, or it reschedules against stale data
  /// and announces nothing — which is exactly what it exists to do.
  Future<List<MandaliSession>> fetchSessions(
    String id, {
    int limit = 30,
  }) async {
    try {
      final snap = await _col
          .doc(id)
          .collection('sessions')
          .orderBy('scheduledAt')
          .limit(limit)
          .get();
      final list = snap.docs.map(MandaliSession.fromDoc).toList();
      await MandaliCache.instance.saveSessions(id, list);
      return list;
    } catch (_) {
      return MandaliCache.instance.sessions(id) ?? const [];
    }
  }

  /// Members once, from the server, for the same reason as [fetchSessions].
  Future<List<MandaliMember>> fetchMembers(String id) async {
    try {
      final snap = await _col.doc(id).collection('members').get();
      final list = snap.docs.map(MandaliMember.fromDoc).toList()
        ..sort(_byRotation);
      await MandaliCache.instance.saveMembers(id, list);
      return list;
    } catch (_) {
      final cached =
          MandaliCache.instance.members(id) ?? const <MandaliMember>[];
      return [...cached]..sort(_byRotation);
    }
  }

  /// The mandalis this device belongs to, remembered locally by the caller.
  ///
  /// Fetched in parallel, not one after another: this used to await each
  /// group in turn, so three mandalis meant three round trips back to back
  /// before the list appeared.
  Future<({List<Mandali> mandalis, bool anyFromCache})> fetchMany(
    Iterable<String> ids,
  ) async {
    final results = await Future.wait(ids.map((id) => fetchTracked(id)));
    final out = [
      for (final r in results)
        if (r.mandali != null) r.mandali!,
    ];
    out.sort((a, b) => a.name.compareTo(b.name));
    return (
      mandalis: out,
      anyFromCache: results.any((r) => r.fromCache && r.mandali != null),
    );
  }

  // ------------------------------------------------------------ writing

  /// Creates the group and adds the creator as its first member, at
  /// position 1. Returns the new id, which is also the join code.
  Future<String> create({
    required String name,
    required MandaliMode mode,
    required String adminName,
  }) async {
    final me = await ensureSignedIn();

    // A collision would overwrite someone else's group, so claim the id in a
    // transaction that fails if the document already exists.
    String? id;
    for (var attempt = 0; attempt < 5 && id == null; attempt++) {
      final candidate = newCode();
      final ref = _col.doc(candidate);
      try {
        await _db.runTransaction((tx) async {
          final snap = await tx.get(ref);
          if (snap.exists) throw _CodeTaken();
          tx.set(ref, {
            'name': name.trim(),
            'createdBy': me,
            'admins': [me],
            'mode': mode.wire,
            'memberCount': 1,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        });
        id = candidate;
      } on _CodeTaken {
        continue;
      }
    }
    if (id == null) {
      throw StateError('Could not allocate a mandali code');
    }

    // The admin's own row. Written separately because the rules validate the
    // member document on its own terms.
    await _col.doc(id).collection('members').doc(me).set({
      'name': adminName.trim(),
      'role': 'admin',
      'position': 1,
      'joinedAt': FieldValue.serverTimestamp(),
    });

    // Seed the cache so the screen that opens next renders immediately
    // rather than waiting for the first snapshot to come back.
    await MandaliCache.instance.saveMandali(
      Mandali(
        id: id,
        name: name.trim(),
        createdBy: me,
        admins: [me],
        mode: mode,
        memberCount: 1,
      ),
    );
    await MandaliCache.instance.saveMembers(id, [
      MandaliMember(
        uid: me,
        name: adminName.trim(),
        position: 1,
        isAdmin: true,
      ),
    ]);
    return id;
  }

  /// Join by code. Idempotent: re-scanning the QR updates the name rather
  /// than failing, and never disturbs a position the admin has set.
  Future<Mandali> join({required String id, required String name}) async {
    final me = await ensureSignedIn();
    final mandali = await fetch(id);
    if (mandali == null) {
      throw StateError('No mandali with that code');
    }

    final ref = _col.doc(id).collection('members').doc(me);
    final existing = await ref.get();
    if (existing.exists) {
      await ref.update({
        'name': name.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } else {
      // No 'position' key: the rules reject a joiner who sets their own.
      await ref.set({
        'name': name.trim(),
        'role': 'member',
        'joinedAt': FieldValue.serverTimestamp(),
      });
      await _col.doc(id).update({'memberCount': FieldValue.increment(1)});
    }
    // Cached here, not left to the next screen's stream, so the mandali
    // screen has something to draw on its very first frame.
    await MandaliCache.instance.saveMandali(mandali);
    return mandali;
  }

  /// Makes [memberUid] an admin as well.
  ///
  /// Both writes matter: `admins` on the mandali is what the security rules
  /// read, and `role` on the member row is what the member list shows. One
  /// without the other gives someone powers that do not appear anywhere, or
  /// a badge that does nothing.
  Future<void> promoteToAdmin(String id, String memberUid) async {
    await _col.doc(id).update({
      'admins': FieldValue.arrayUnion([memberUid]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _col.doc(id).collection('members').doc(memberUid).update({
      'role': 'admin',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Takes admin away from [memberUid].
  ///
  /// Refused for the last one: the rules enforce it too, but failing here
  /// gives a message instead of a permission error.
  Future<void> demoteAdmin(String id, String memberUid) async {
    final mandali = await fetch(id);
    if (mandali == null) return;
    if (mandali.admins.length <= 1 && mandali.admins.contains(memberUid)) {
      throw StateError('A mandali must keep at least one admin');
    }
    await _col.doc(id).update({
      'admins': FieldValue.arrayRemove([memberUid]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _col.doc(id).collection('members').doc(memberUid).update({
      'role': 'member',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Hands the mandali to [memberUid] and steps down in one go.
  ///
  /// Promote first, then drop out. The other order would leave no admin for
  /// an instant, and the rules would refuse the write anyway.
  Future<void> transferAdmin(String id, String memberUid) async {
    await promoteToAdmin(id, memberUid);
    final me = uid;
    if (me == null || me == memberUid) return;
    await _col.doc(id).update({
      'admins': FieldValue.arrayRemove([me]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _col.doc(id).collection('members').doc(me).update({
      'role': 'member',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Whether this device may leave without stranding the group.
  ///
  /// The last admin cannot: their row would go while their uid stayed in
  /// `admins`, leaving a mandali with an admin who is not in it and no way
  /// to appoint another.
  bool isLastAdmin(Mandali mandali) =>
      mandali.isAdmin(uid) && mandali.admins.length <= 1;

  /// Deletes the mandali, its members and its sessions.
  ///
  /// For the last admin who wants out of a group that is finished. Firestore
  /// does not cascade, so the subcollections are removed first — skipping
  /// them would leave orphaned documents that nothing can reach.
  Future<void> deleteMandali(String id) async {
    for (final sub in ['sessions', 'members']) {
      final snap = await _col.doc(id).collection(sub).get();
      for (var i = 0; i < snap.docs.length; i += 400) {
        final batch = _db.batch();
        for (final doc in snap.docs.skip(i).take(400)) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
    }
    await _col.doc(id).delete();
    await MandaliChanges.instance.forget(id);
    await MandaliCache.instance.forget(id);
  }

  Future<void> leave(String id) async {
    final me = uid;
    if (me == null) return;
    await _col.doc(id).collection('members').doc(me).delete();
    await _col.doc(id).update({'memberCount': FieldValue.increment(-1)});
    // Otherwise rejoining later would announce the whole programme as new.
    await MandaliChanges.instance.forget(id);
    await MandaliCache.instance.forget(id);
  }

  /// Pauses the mandali until [until], with a reason everyone can see.
  ///
  /// Nothing is deleted. The programme stays exactly as it was and starts
  /// running again on its own once the date passes, because the alternative
  /// — cancelling eight weeks of sessions and re-entering them afterwards —
  /// is work nobody will do at a time like that.
  Future<void> suspend(
    String id, {
    required DateTime until,
    String? reason,
  }) async {
    await _col.doc(id).update({
      'suspendedUntil': Timestamp.fromDate(until),
      'suspendReason': reason?.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await MandaliReminderService.instance.sync();
  }

  Future<void> resume(String id) async {
    await _col.doc(id).update({
      'suspendedUntil': FieldValue.delete(),
      'suspendReason': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await MandaliReminderService.instance.sync();
  }

  Future<void> setMode(String id, MandaliMode mode) => _col.doc(id).update({
    'mode': mode.wire,
    'updatedAt': FieldValue.serverTimestamp(),
  });

  /// Writes positions 1..n to match the given order, in one batch so the line
  /// is never briefly half-renumbered.
  Future<void> reorder(String id, List<MandaliMember> ordered) async {
    final batch = _db.batch();
    final members = _col.doc(id).collection('members');
    for (var i = 0; i < ordered.length; i++) {
      batch.update(members.doc(ordered[i].uid), {'position': i + 1});
    }
    await batch.commit();
  }

  Future<void> updateMember(
    String id,
    String memberUid, {
    String? name,
    String? houseLabel,
  }) => _col.doc(id).collection('members').doc(memberUid).update({
    if (name != null) 'name': name.trim(),
    if (houseLabel != null) 'houseLabel': houseLabel.trim(),
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Future<void> removeMember(String id, String memberUid) async {
    await _col.doc(id).collection('members').doc(memberUid).delete();
    await _col.doc(id).update({'memberCount': FieldValue.increment(-1)});
  }

  // ----------------------------------------------------------- sessions

  Future<void> addSession(
    String id, {
    required DateTime scheduledAt,
    required String venueLabel,
    String? hostUid,
    bool isMandir = false,
    String? note,
    int durationMinutes = 120,
  }) async {
    await _col.doc(id).collection('sessions').add({
      'durationMinutes': durationMinutes,
      'scheduledAt': Timestamp.fromDate(scheduledAt),
      'venueLabel': venueLabel.trim(),
      'hostUid': hostUid,
      'isMandir': isMandir,
      'status': SessionStatus.upcoming.wire,
      'note': note?.trim(),
      'createdAt': FieldValue.serverTimestamp(),
      'createdBy': uid,
    });
    // The programme changed, so this device's reminders are now stale.
    await MandaliReminderService.instance.sync();
  }

  /// Marks one session ongoing and every other upcoming one not. Only one
  /// kirtan can be happening, and the card at the top of the screen reads
  /// whichever is marked.
  Future<void> setOngoing(String id, String sessionId) async {
    final sessions = _col.doc(id).collection('sessions');
    final all = await sessions.get();
    final batch = _db.batch();
    for (final doc in all.docs) {
      final isTarget = doc.id == sessionId;
      final current = SessionStatus.parse(doc.data()['status'] as String?);
      if (isTarget) {
        batch.update(doc.reference, {'status': SessionStatus.ongoing.wire});
      } else if (current == SessionStatus.ongoing) {
        batch.update(doc.reference, {'status': SessionStatus.done.wire});
      }
    }
    await batch.commit();
  }

  Future<void> setSessionStatus(String id, String sessionId, SessionStatus s) =>
      _col.doc(id).collection('sessions').doc(sessionId).update({
        'status': s.wire,
      });

  Future<void> deleteSession(String id, String sessionId) =>
      _col.doc(id).collection('sessions').doc(sessionId).delete();

  /// Fills the rotation forward: one session per week, following the line
  /// from whoever is next, so the representative does not enter them by hand.
  Future<void> generateFromLine(
    String id, {
    required List<MandaliMember> ordered,
    required DateTime firstDate,
    int weeks = 8,
  }) async {
    if (ordered.isEmpty) return;
    final batch = _db.batch();
    final sessions = _col.doc(id).collection('sessions');
    for (var i = 0; i < weeks; i++) {
      final who = ordered[i % ordered.length];
      batch.set(sessions.doc(), {
        'scheduledAt': Timestamp.fromDate(firstDate.add(Duration(days: 7 * i))),
        'venueLabel': who.venue,
        'hostUid': who.uid,
        'isMandir': false,
        'status': SessionStatus.upcoming.wire,
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': uid,
      });
    }
    await batch.commit();
    await MandaliReminderService.instance.sync();
  }
}

class _CodeTaken implements Exception {}
