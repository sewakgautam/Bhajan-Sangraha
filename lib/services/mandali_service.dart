import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show StringCharacters;

import '../models/mandali.dart';
import 'identity_guard.dart';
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
  /// pairs people confuse: O/0, I/1, L.
  static const _alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  static final _rng = Random.secure();

  /// How many characters a NEW code gets.
  ///
  /// Four, because these are shouted across a room and typed by elderly
  /// members on a phone keypad, and every extra character is another one to
  /// get wrong. Four of this 31-character alphabet is 923,521 combinations,
  /// which [create] still allocates with a transaction so two groups can
  /// never share one.
  ///
  /// Be aware of what this trades away: 923,521 is small enough to
  /// enumerate, so a code is a convenience, not a secret. That is why it
  /// only lets somebody ASK to join, and why the rules keep member names and
  /// the programme to the members. A guessed code shows the mandali's name.
  static const codeLength = 4;

  /// Codes issued before [codeLength] was shortened. Still valid forever —
  /// existing groups keep working and their QR codes keep scanning.
  static const legacyCodeLength = 8;

  static String newCode() => List.generate(
    codeLength,
    (_) => _alphabet[_rng.nextInt(_alphabet.length)],
  ).join();

  /// The uid every call here needs, signing the device in anonymously if it
  /// has no identity at all.
  ///
  /// Through [IdentityGuard] rather than calling signInAnonymously() on a
  /// null currentUser: null also means "not restored yet" and "session
  /// lost", and an anonymous uid written over a real account detaches this
  /// person from their own mandali membership permanently. It throws
  /// [SessionLostException] in that case, which is recoverable — signing in
  /// again returns the same uid — where an anonymous overwrite is not.
  ///
  /// This matters most in the Workmanager isolate behind
  /// MandaliReminderService.sync, which initialises Firebase from scratch
  /// and so is the likeliest place to see a null that is not real.
  /// How long a read may take before the copy on this phone is used instead.
  static const _readTimeout = Duration(seconds: 10);

  /// How long to wait for the server to confirm a write.
  static const _ackTimeout = Duration(seconds: 6);

  /// Longest name the security rules accept, for a person or a mandali.
  static const maxNameLength = 60;

  /// Trimmed, and cut to what the rules accept. A longer one is refused by
  /// the server, which used to surface as an unexplained failure — or, when
  /// joining, not at all.
  static String cleanName(String raw) {
    final name = raw.trim();
    if (name.length <= maxNameLength) return name;
    // By whole characters, so a Devanagari conjunct is never split.
    final out = StringBuffer();
    for (final c in name.characters) {
      if (out.length + c.length > maxNameLength) break;
      out.write(c);
    }
    return out.toString().trim();
  }

  /// Waits for the server to confirm [write], but not for ever.
  ///
  /// A Firestore write is safe on the phone the moment it is made, yet its
  /// future completes only when the SERVER acknowledges it — so awaiting one
  /// with no connection waits until there is one, and whatever was meant to
  /// happen next never does. True means the server has it; false means it is
  /// queued and will be sent. A refusal still throws.
  static Future<bool> _sent(Future<void> write) async {
    try {
      await write.timeout(_ackTimeout);
      return true;
    } on TimeoutException {
      return false;
    }
  }

  Future<String> ensureSignedIn() async =>
      IdentityGuard.instance.requireIdentity();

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
      final d = await _col.doc(id).get().timeout(_readTimeout);
      if (!d.exists) {
        // Offline, get() does not throw — Firestore answers from its own
        // cache, and a document this device has never read comes back as
        // "does not exist" with isFromCache set. Reporting that as a
        // deletion is how the mandali list used to drop a group the user
        // had only just joined, permanently: fetchMany puts it in `missing`
        // and the home screen then calls MyMandalis.remove() on it.
        if (d.metadata.isFromCache) {
          return (mandali: MandaliCache.instance.mandali(id), fromCache: true);
        }
        return (mandali: null, fromCache: false);
      }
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

  /// The part of the programme anybody still needs: the last week onwards.
  ///
  /// Not simply the first N by date. That is the OLDEST N, so once a mandali
  /// had held twenty kirtans every new one fell off the end of the query and
  /// the screen said nothing was planned, for good.
  Query<Map<String, dynamic>> _programme(String id) => _col
      .doc(id)
      .collection('sessions')
      .where(
        'scheduledAt',
        isGreaterThanOrEqualTo: Timestamp.fromDate(
          DateTime.now().subtract(const Duration(days: 7)),
        ),
      )
      .orderBy('scheduledAt')
      .limit(60);

  Stream<List<MandaliSession>> watchSessions(String id) =>
      _cacheFirst<List<MandaliSession>>(
        MandaliCache.instance.sessions(id),
        _programme(
          id,
        ).snapshots().map((s) => s.docs.map(MandaliSession.fromDoc).toList()),
        (list) => MandaliCache.instance.saveSessions(id, list),
      );

  /// Sessions once, from the server.
  ///
  /// Not `watchSessions(id).first`: that stream is cache-first, so `.first`
  /// hands back the copy already on disk. The reminder sync needs what the
  /// representative actually changed, or it reschedules against stale data
  /// and announces nothing — which is exactly what it exists to do.
  ///
  /// [fromCache] says whether the server actually answered. It matters to
  /// anything that compares programmes: a partial local copy looks exactly
  /// like kirtans having been cancelled.
  Future<({List<MandaliSession> sessions, bool fromCache})> fetchSessions(
    String id,
  ) async {
    try {
      final snap = await _programme(id).get().timeout(_readTimeout);
      final list = snap.docs.map(MandaliSession.fromDoc).toList();
      if (snap.metadata.isFromCache) {
        final saved = MandaliCache.instance.sessions(id);
        return (sessions: saved ?? list, fromCache: true);
      }
      await MandaliCache.instance.saveSessions(id, list);
      return (sessions: list, fromCache: false);
    } catch (_) {
      return (
        sessions:
            MandaliCache.instance.sessions(id) ?? const <MandaliSession>[],
        fromCache: true,
      );
    }
  }

  /// Members once, from the server, for the same reason as [fetchSessions].
  Future<List<MandaliMember>> fetchMembers(String id) async {
    try {
      final snap = await _col
          .doc(id)
          .collection('members')
          .get()
          .timeout(_readTimeout);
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
  Future<({List<Mandali> mandalis, bool anyFromCache, List<String> missing})>
  fetchMany(Iterable<String> ids) async {
    final list = ids.toList();
    final results = await Future.wait(list.map((id) => fetchTracked(id)));
    final out = [
      for (final r in results)
        if (r.mandali != null) r.mandali!,
    ];
    out.sort((a, b) => a.name.compareTo(b.name));
    return (
      mandalis: out,
      anyFromCache: results.any((r) => r.fromCache && r.mandali != null),
      // Gone for good, not merely unreachable. fetchTracked only reports a
      // null without fromCache when the read SUCCEEDED and the document was
      // not there — a mandali the representative deleted. A network failure
      // comes back from the cache instead, so this never drops a group just
      // because the phone is offline.
      missing: [
        for (var i = 0; i < list.length; i++)
          if (results[i].mandali == null && !results[i].fromCache) list[i],
      ],
    );
  }

  // --------------------------------------------------------------- rsvp

  /// Who has answered for one kirtan.
  ///
  /// Cache-first like the rest: the host opens this on the evening itself,
  /// in a village, often with no signal.
  Stream<List<MandaliRsvp>> watchRsvps(String id, String sessionId) =>
      _cacheFirst<List<MandaliRsvp>>(
        MandaliCache.instance.rsvps(id, sessionId),
        _col
            .doc(id)
            .collection('sessions')
            .doc(sessionId)
            .collection('rsvps')
            .snapshots()
            .map((s) => s.docs.map(MandaliRsvp.fromDoc).toList()),
        (list) => MandaliCache.instance.saveRsvps(id, sessionId, list),
      );

  /// Answers for this device. [name] is stored alongside so the host can
  /// read the list without resolving uids.
  Future<bool> setRsvp(
    String id,
    String sessionId, {
    required RsvpStatus status,
    required String name,
  }) async {
    final me = await ensureSignedIn();
    return _sent(
      _col
          .doc(id)
          .collection('sessions')
          .doc(sessionId)
          .collection('rsvps')
          .doc(me)
          .set({
            'status': status.wire,
            'name': cleanName(name),
            'updatedAt': FieldValue.serverTimestamp(),
          }),
    );
  }

  /// Takes back this device's answer, as if it had not been given.
  Future<bool> clearRsvp(String id, String sessionId) async {
    final me = await ensureSignedIn();
    return _sent(
      _col
          .doc(id)
          .collection('sessions')
          .doc(sessionId)
          .collection('rsvps')
          .doc(me)
          .delete(),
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
            'name': cleanName(name),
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
    await _sent(
      _col.doc(id).collection('members').doc(me).set({
        'name': cleanName(adminName),
        'role': 'admin',
        'position': 1,
        'joinedAt': FieldValue.serverTimestamp(),
      }),
    );

    // Seed the cache so the screen that opens next renders immediately
    // rather than waiting for the first snapshot to come back.
    await MandaliCache.instance.saveMandali(
      Mandali(
        id: id,
        name: cleanName(name),
        createdBy: me,
        admins: [me],
        mode: mode,
        memberCount: 1,
      ),
    );
    await MandaliCache.instance.saveMembers(id, [
      MandaliMember(
        uid: me,
        name: cleanName(adminName),
        position: 1,
        isAdmin: true,
      ),
    ]);
    return id;
  }

  // ------------------------------------------------------ asking to join
  //
  // Nobody adds themselves. Scanning the QR leaves a request, and a
  // representative answers it. The code is short enough to guess, so having
  // one cannot be what lets somebody in.

  /// Asks to join. True when the server has the request, false when it is
  /// waiting on this phone for a connection.
  ///
  /// Safe to repeat: asking again corrects the name.
  Future<bool> requestToJoin({required String id, required String name}) async {
    final me = await ensureSignedIn();
    return _sent(
      _col.doc(id).collection('requests').doc(me).set({
        'name': cleanName(name),
        'createdAt': FieldValue.serverTimestamp(),
      }),
    );
  }

  /// Takes this person's own request back.
  Future<bool> cancelRequest(String id) async {
    final me = await ensureSignedIn();
    return _sent(_col.doc(id).collection('requests').doc(me).delete());
  }

  /// Whether this person is in [id], waiting, or neither, from the server.
  /// Throws when the server cannot be reached.
  Future<MandaliStanding> standing(String id) async {
    final me = await ensureSignedIn();
    const server = GetOptions(source: Source.server);
    final mandali = _col.doc(id);
    // The request before the row. Being added swaps one for the other in a
    // single step, so in this order one of the two is always seen.
    final request = await mandali
        .collection('requests')
        .doc(me)
        .get(server)
        .timeout(_readTimeout);
    if (request.exists) return MandaliStanding.waiting;
    final row = await mandali
        .collection('members')
        .doc(me)
        .get(server)
        .timeout(_readTimeout);
    if (row.exists) return MandaliStanding.member;
    // A representative without a row still runs the group.
    final doc = await mandali.get(server).timeout(_readTimeout);
    return doc.exists && Mandali.fromDoc(doc).isAdmin(me)
        ? MandaliStanding.member
        : MandaliStanding.none;
  }

  /// Completes when this person's request to join [id] has been answered.
  Stream<void> watchAnswer(String id) {
    final me = uid;
    if (me == null) return const Stream.empty();
    return _col
        .doc(id)
        .collection('requests')
        .doc(me)
        .snapshots(includeMetadataChanges: true)
        // Missing from this phone's own cache says nothing.
        .where((d) => !d.exists && !d.metadata.isFromCache)
        .take(1)
        .map((_) {});
  }

  Query<Map<String, dynamic>> _requests(String id) =>
      _col.doc(id).collection('requests').orderBy('createdAt').limit(50);

  /// Who is waiting, longest first. For representatives only.
  Stream<List<MandaliRequest>> watchRequests(String id) => _requests(id)
      .snapshots()
      .map((s) => s.docs.map(MandaliRequest.fromDoc).toList());

  /// As [watchRequests], once, from the server. Throws when it cannot be
  /// reached.
  Future<List<MandaliRequest>> fetchRequests(String id) async {
    final snap = await _requests(
      id,
    ).get(const GetOptions(source: Source.server)).timeout(_readTimeout);
    return snap.docs.map(MandaliRequest.fromDoc).toList();
  }

  /// Adds somebody who asked. Returns their number in the line, or null in a
  /// mandali that has none.
  ///
  /// A transaction, so this needs a connection, on purpose. Two
  /// representatives can answer the same person, or two people, at the same
  /// moment, and nobody may be counted twice or given a number already
  /// taken. Every answer also writes the mandali itself, so of two at once
  /// the second starts over and finds the line as the first one left it.
  ///
  /// Throws [RequestGoneException] if it was withdrawn or answered already.
  Future<int?> approveRequest(String id, String memberUid) async {
    await ensureSignedIn();
    final ref = _col.doc(id);
    final request = ref.collection('requests').doc(memberUid);
    final row = ref.collection('members').doc(memberUid);
    return _db.runTransaction<int?>((tx) async {
      final mandali = await tx.get(ref);
      final asked = await tx.get(request);
      final existing = await tx.get(row);
      if (!mandali.exists || !asked.exists) throw const RequestGoneException();
      if (existing.exists) {
        tx.delete(request);
        return (existing.data()?['position'] as num?)?.toInt();
      }

      int? position;
      if (Mandali.fromDoc(mandali).mode == MandaliMode.line) {
        final members = await ref
            .collection('members')
            .get(const GetOptions(source: Source.server));
        position =
            members.docs
                .map((d) => (d.data()['position'] as num?)?.toInt() ?? 0)
                .fold(0, max) +
            1;
      }
      tx.set(row, {
        'name': cleanName((asked.data()?['name'] as String?) ?? ''),
        'role': 'member',
        'position': ?position,
        'joinedAt': FieldValue.serverTimestamp(),
      });
      tx.update(ref, {
        'memberCount': FieldValue.increment(1),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.delete(request);
      return position;
    }, timeout: const Duration(seconds: 15));
  }

  /// Says no. Leaves nothing behind but the request being gone.
  Future<bool> declineRequest(String id, String memberUid) =>
      _sent(_col.doc(id).collection('requests').doc(memberUid).delete());

  /// Makes [memberUid] an admin as well.
  ///
  /// Both writes matter: `admins` on the mandali is what the security rules
  /// read, and `role` on the member row is what the member list shows. One
  /// without the other gives someone powers that do not appear anywhere, or
  /// a badge that does nothing.
  Future<bool> promoteToAdmin(String id, String memberUid) async {
    // One batch, not two updates. `admins` is what the rules and the UI
    // obey; `role` only labels the row. Writing them separately let the
    // two disagree, which showed someone the representative badge while
    // every control stayed disabled.
    final batch = _db.batch();
    batch.update(_col.doc(id), {
      'admins': FieldValue.arrayUnion([memberUid]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.update(_col.doc(id).collection('members').doc(memberUid), {
      'role': 'admin',
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return _sent(batch.commit());
  }

  /// Takes admin away from [memberUid].
  ///
  /// Refused for the last one: the rules enforce it too, but failing here
  /// gives a message instead of a permission error.
  Future<bool> demoteAdmin(String id, String memberUid) async {
    final mandali = await fetch(id);
    if (mandali == null) throw StateError('No such mandali: $id');
    if (mandali.admins.length <= 1 && mandali.admins.contains(memberUid)) {
      throw const LastAdminException();
    }
    final batch = _db.batch();
    batch.update(_col.doc(id), {
      'admins': FieldValue.arrayRemove([memberUid]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.update(_col.doc(id).collection('members').doc(memberUid), {
      'role': 'member',
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return _sent(batch.commit());
  }

  /// Hands the mandali to [memberUid] and steps down in one go.
  ///
  /// Promote first, then drop out. The other order would leave no admin for
  /// an instant, and the rules would refuse the write anyway.
  Future<bool> transferAdmin(String id, String memberUid) async {
    // If this one is only queued the next is queued behind it: Firestore
    // sends them in order, so there is still never a moment with no admin.
    final sent = await promoteToAdmin(id, memberUid);
    final me = uid;
    if (me == null || me == memberUid) return sent;
    final batch = _db.batch();
    batch.update(_col.doc(id), {
      'admins': FieldValue.arrayRemove([me]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.update(_col.doc(id).collection('members').doc(me), {
      'role': 'member',
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return _sent(batch.commit());
  }

  /// Whether this device may leave without stranding the group.
  ///
  /// The last admin cannot: their row would go while their uid stayed in
  /// `admins`, leaving a mandali with an admin who is not in it and no way
  /// to appoint another.
  bool isLastAdmin(Mandali mandali) =>
      mandali.isAdmin(uid) && mandali.admins.length <= 1;

  /// Deletes every document in [query], in batches.
  ///
  /// Returns how many it deleted, so a caller can sweep a second time: a
  /// phone that was offline can deliver a join or an RSVP after the first
  /// pass has already read the collection, and that write lands in a
  /// collection whose parent is about to go.
  Future<int> _deleteAll(Query<Map<String, dynamic>> query) async {
    final snap = await query
        .get(const GetOptions(source: Source.server))
        .timeout(_readTimeout);
    for (var i = 0; i < snap.docs.length; i += 400) {
      final batch = _db.batch();
      for (final doc in snap.docs.skip(i).take(400)) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
    return snap.docs.length;
  }

  /// Deletes the mandali and everything underneath it.
  ///
  /// For the last admin who wants out of a group that is finished. Firestore
  /// does not cascade — deleting a document leaves its subcollections
  /// behind as unreachable orphans — so this walks the whole tree, deepest
  /// first.
  ///
  /// That includes each session's `rsvps`, which an earlier version missed:
  /// it deleted the session documents and left their RSVP rows under them,
  /// so three deleted mandalis in production were found still holding
  /// people's names and attendance. An RSVP row is somebody's name, and a
  /// group that has been deleted must not keep it.
  Future<void> deleteMandali(String id) async {
    // This walks the whole tree and has to see all of it, so it needs the
    // server. Asking first means an offline attempt says so within seconds,
    // rather than hanging half way with the flag below already queued.
    await _col
        .doc(id)
        .get(const GetOptions(source: Source.server))
        .timeout(_readTimeout);

    // Announce the intent before touching anything. The rules refuse to let
    // the last admin delete their own member row, which is what stops
    // someone walking out and stranding the group — but clearing the
    // members subcollection means deleting exactly that row, so without
    // this flag a mandali anyone else had joined could not be deleted at
    // all.
    await _col.doc(id).update({
      'deleting': true,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    // Two passes. The first clears what is there, the second catches a
    // write that arrived while the first was running — a phone that was
    // offline can still deliver a join or an RSVP — and costs nothing once
    // there is nothing left to find.
    final sessionIds = <String>{};
    for (var pass = 0; pass < 2; pass++) {
      final sessions = await _col
          .doc(id)
          .collection('sessions')
          .get(const GetOptions(source: Source.server));
      sessionIds.addAll(sessions.docs.map((d) => d.id));

      var removed = 0;
      // Every session id seen so far, not just the ones still listed: an
      // RSVP can land under a session this loop has already deleted, and a
      // client cannot list a document that no longer exists — so the ids
      // have to be remembered rather than re-read.
      for (final sessionId in sessionIds) {
        removed += await _deleteAll(
          _col
              .doc(id)
              .collection('sessions')
              .doc(sessionId)
              .collection('rsvps'),
        );
      }
      removed += await _deleteAll(_col.doc(id).collection('sessions'));
      removed += await _deleteAll(_col.doc(id).collection('requests'));
      removed += await _deleteAll(_col.doc(id).collection('members'));
      if (removed == 0) break;
    }

    // The mandali document last: the rules check admin rights by reading
    // it, so deleting it first would deny every cascade above.
    await _col.doc(id).delete();
    await MandaliChanges.instance.forget(id);
    await MandaliCache.instance.forget(id);
  }

  Future<void> leave(String id) async {
    final me = uid;
    if (me == null) return;
    final row = _col.doc(id).collection('members').doc(me);
    if ((await fetch(id))?.isAdmin(me) ?? false) {
      // A representative's uid has to leave `admins` with them. Deleting
      // only the row left somebody who had walked out still able to change
      // everything, and counted by the "keep at least one admin" checks — so
      // the last person actually there could step down and strand the group.
      final batch = _db.batch();
      batch.update(_col.doc(id), {
        'admins': FieldValue.arrayRemove([me]),
        'memberCount': FieldValue.increment(-1),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      batch.delete(row);
      await _sent(batch.commit());
    } else {
      await _sent(row.delete());
      // Not awaited and not fatal, for the same reason as the increment in
      // join(): the count is a convenience, and neither a refusal nor a dead
      // connection may skip the cleanup below — that left the group sitting
      // in the cache on a phone that had already left it.
      unawaited(
        _col
            .doc(id)
            .update({'memberCount': FieldValue.increment(-1)})
            .catchError((Object e) {
              debugPrint('[Mandali] memberCount decrement failed: $e');
            }),
      );
    }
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
  Future<bool> suspend(
    String id, {
    required DateTime until,
    String? reason,
  }) async {
    final sent = await _sent(
      _col.doc(id).update({
        'suspendedUntil': Timestamp.fromDate(until),
        'suspendReason': reason?.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
    );
    _refreshReminders();
    return sent;
  }

  Future<bool> resume(String id) async {
    final sent = await _sent(
      _col.doc(id).update({
        'suspendedUntil': FieldValue.delete(),
        'suspendReason': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
    );
    _refreshReminders();
    return sent;
  }

  /// Rebuilds this phone's alarms after the programme changed.
  ///
  /// Not awaited by the caller, and never its failure: the change is already
  /// saved by the time this runs, so a reminder problem must not be reported
  /// as "that did not work" — which is how the same kirtan gets added twice.
  void _refreshReminders() {
    unawaited(() async {
      try {
        await MandaliReminderService.instance.sync();
      } catch (e) {
        debugPrint('[Mandali] reminder refresh failed: $e');
      }
    }());
  }

  /// Renames the mandali and sets how its kirtan is arranged. The programme
  /// and everybody's place in the line stay as they are.
  Future<bool> updateMandali(
    String id, {
    required String name,
    required MandaliMode mode,
  }) async {
    final sent = await _sent(
      _col.doc(id).update({
        'name': cleanName(name),
        'mode': mode.wire,
        'updatedAt': FieldValue.serverTimestamp(),
      }),
    );
    _refreshReminders(); // they carry the name
    return sent;
  }

  /// Writes positions 1..n to match the given order, in one batch so the line
  /// is never briefly half-renumbered.
  Future<bool> reorder(String id, List<MandaliMember> ordered) async {
    final batch = _db.batch();
    final members = _col.doc(id).collection('members');
    for (var i = 0; i < ordered.length; i++) {
      batch.update(members.doc(ordered[i].uid), {'position': i + 1});
    }
    return _sent(batch.commit());
  }

  /// Corrects a member's name and what their house is called. Anyone may do
  /// it for themselves, a representative for everybody.
  Future<bool> updateMember(
    String id,
    String memberUid, {
    required String name,
    required String houseLabel,
  }) => _sent(
    _col.doc(id).collection('members').doc(memberUid).update({
      'name': cleanName(name),
      'houseLabel': cleanName(houseLabel),
      'updatedAt': FieldValue.serverTimestamp(),
    }),
  );

  /// Takes someone out of the group, along with any representative rights.
  ///
  /// `admins` is what the rules obey, so removing only the member row left a
  /// removed representative able to rename the mandali, change its programme
  /// or delete it outright.
  Future<bool> removeMember(String id, String memberUid) async {
    final batch = _db.batch();
    batch.delete(_col.doc(id).collection('members').doc(memberUid));
    batch.update(_col.doc(id), {
      'admins': FieldValue.arrayRemove([memberUid]),
      'memberCount': FieldValue.increment(-1),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return _sent(batch.commit());
  }

  // ----------------------------------------------------------- sessions

  Future<bool> addSession(
    String id, {
    required DateTime scheduledAt,
    required String venueLabel,
    String? hostUid,
    bool isMandir = false,
    String? note,
    int durationMinutes = 120,
  }) async {
    final sent = await _sent(
      _col.doc(id).collection('sessions').add({
        'durationMinutes': durationMinutes,
        'scheduledAt': Timestamp.fromDate(scheduledAt),
        'venueLabel': venueLabel.trim(),
        'hostUid': hostUid,
        'isMandir': isMandir,
        'status': SessionStatus.upcoming.wire,
        'note': note?.trim(),
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': uid,
      }),
    );
    // The programme changed, so this device's reminders are now stale.
    _refreshReminders();
    return sent;
  }

  /// Marks one session ongoing and every other upcoming one not. Only one
  /// kirtan can be happening, and the card at the top of the screen reads
  /// whichever is marked.
  Future<bool> setOngoing(String id, String sessionId) async {
    final sessions = _col.doc(id).collection('sessions');
    final all = await sessions.get().timeout(_readTimeout);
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
    return _sent(batch.commit());
  }

  Future<bool> setSessionStatus(String id, String sessionId, SessionStatus s) =>
      _sent(
        _col.doc(id).collection('sessions').doc(sessionId).update({
          'status': s.wire,
        }),
      );

  /// Removes one kirtan from the programme, and the answers to it.
  ///
  /// The RSVPs go first, for the same reason as in [deleteMandali]: a
  /// deleted session used to leave its rsvps subcollection behind, holding
  /// the names of everyone who had answered, reachable by nothing.
  Future<void> deleteSession(String id, String sessionId) async {
    final session = _col.doc(id).collection('sessions').doc(sessionId);
    await _deleteAll(session.collection('rsvps'));
    await session.delete();
    _refreshReminders();
  }

  /// Fills the rotation forward: one session per week, following the line
  /// from whoever is next, so the representative does not enter them by hand.
  Future<bool> generateFromLine(
    String id, {
    required List<MandaliMember> ordered,
    required DateTime firstDate,
    int weeks = 8,
  }) async {
    if (ordered.isEmpty) return true;
    final batch = _db.batch();
    final sessions = _col.doc(id).collection('sessions');
    for (var i = 0; i < weeks; i++) {
      final who = ordered[i % ordered.length];
      batch.set(sessions.doc(), {
        'scheduledAt': Timestamp.fromDate(
          // By calendar day, not by 168 hours: abroad, a clock change part
          // way through would move every later kirtan by an hour.
          DateTime(
            firstDate.year,
            firstDate.month,
            firstDate.day + 7 * i,
            firstDate.hour,
            firstDate.minute,
          ),
        ),
        'venueLabel': who.venue,
        'hostUid': who.uid,
        'isMandir': false,
        'status': SessionStatus.upcoming.wire,
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': uid,
      });
    }
    final sent = await _sent(batch.commit());
    _refreshReminders();
    return sent;
  }
}

/// Where somebody is with one mandali.
enum MandaliStanding { member, waiting, none }

class _CodeTaken implements Exception {}

/// The request was taken back, or another representative answered it first.
class RequestGoneException implements Exception {
  const RequestGoneException();
}

/// Refused because it would leave the mandali with nobody to run it.
class LastAdminException implements Exception {
  const LastAdminException();
}
