import 'package:cloud_firestore/cloud_firestore.dart';

/// How the mandali decides whose turn it is to host.
enum MandaliMode {
  /// A fixed rotation: members hold positions 1, 2, 3… and host in turn.
  line,

  /// No fixed order; the representative simply posts a timetable.
  random;

  static MandaliMode parse(String? v) =>
      v == 'random' ? MandaliMode.random : MandaliMode.line;

  String get wire => name;
}

/// A kirtan group. The document id doubles as the join code carried by the QR.
class Mandali {
  const Mandali({
    required this.id,
    required this.name,
    required this.createdBy,
    required this.admins,
    required this.mode,
    this.memberCount = 0,
    this.suspendedUntil,
    this.suspendReason,
  });

  final String id;
  final String name;
  final String createdBy;
  final List<String> admins;
  final MandaliMode mode;
  final int memberCount;

  /// Kirtan is paused until this moment. Set when something happens in the
  /// village — a death, an illness — and the mandali does not meet for a
  /// while. Nothing is deleted: the programme stays, it just does not run,
  /// and resumes on its own once the date passes.
  final DateTime? suspendedUntil;
  final String? suspendReason;

  bool get isSuspended =>
      suspendedUntil != null && suspendedUntil!.isAfter(DateTime.now());

  bool isAdmin(String? uid) => uid != null && admins.contains(uid);

  factory Mandali.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return Mandali(
      id: doc.id,
      name: (d['name'] as String?) ?? '',
      createdBy: (d['createdBy'] as String?) ?? '',
      admins: List<String>.from(d['admins'] as List? ?? const []),
      mode: MandaliMode.parse(d['mode'] as String?),
      memberCount: (d['memberCount'] as num?)?.toInt() ?? 0,
      suspendedUntil: (d['suspendedUntil'] is Timestamp)
          ? (d['suspendedUntil'] as Timestamp).toDate()
          : null,
      suspendReason: d['suspendReason'] as String?,
    );
  }

  /// Round-trips through the Hive cache.
  ///
  /// Plain JSON-able maps rather than a generated Hive adapter: the mandali
  /// models change shape far more often than Bhajan does, and a new typeId
  /// that later disagrees with what is on disk takes the whole box down with
  /// it. Maps degrade to defaults instead.
  factory Mandali.fromMap(Map map) {
    final d = Map<String, dynamic>.from(map);
    final until = d['suspendedUntil'];
    return Mandali(
      id: (d['id'] as String?) ?? '',
      name: (d['name'] as String?) ?? '',
      createdBy: (d['createdBy'] as String?) ?? '',
      admins: List<String>.from(d['admins'] as List? ?? const []),
      mode: MandaliMode.parse(d['mode'] as String?),
      memberCount: (d['memberCount'] as num?)?.toInt() ?? 0,
      suspendedUntil: until is int
          ? DateTime.fromMillisecondsSinceEpoch(until)
          : null,
      suspendReason: d['suspendReason'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'createdBy': createdBy,
    'admins': admins,
    'mode': mode.wire,
    'memberCount': memberCount,
    'suspendedUntil': suspendedUntil?.millisecondsSinceEpoch,
    'suspendReason': suspendReason,
  };
}

/// One person in the mandali.
///
/// [position] is the place in the rotation and is only ever written by an
/// admin — the security rules reject a joiner who tries to set their own.
class MandaliMember {
  const MandaliMember({
    required this.uid,
    required this.name,
    required this.position,
    required this.isAdmin,
    this.houseLabel,
  });

  final String uid;
  final String name;
  final int? position;
  final bool isAdmin;
  final String? houseLabel;

  /// What to call this person's venue in a card: their own label if they gave
  /// one, otherwise "<name> को घर".
  /// Where the kirtan is, written as a place you GO to: "राम को घरमा",
  /// not "राम को घर". Every line this appears in reads as a sentence —
  /// "अर्को हप्ता राम को घरमा" — and the bare noun made those read wrong.
  String get venue {
    final label = houseLabel?.trim();
    if (label != null && label.isNotEmpty) return label;
    return placeOf(name);
  }

  static String placeOf(String name) => '$name को घरमा';

  factory MandaliMember.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return MandaliMember(
      uid: doc.id,
      name: (d['name'] as String?) ?? '',
      position: (d['position'] as num?)?.toInt(),
      isAdmin: (d['role'] as String?) == 'admin',
      houseLabel: d['houseLabel'] as String?,
    );
  }

  factory MandaliMember.fromMap(Map map) {
    final d = Map<String, dynamic>.from(map);
    return MandaliMember(
      uid: (d['uid'] as String?) ?? '',
      name: (d['name'] as String?) ?? '',
      position: (d['position'] as num?)?.toInt(),
      isAdmin: (d['isAdmin'] as bool?) ?? false,
      houseLabel: d['houseLabel'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
    'uid': uid,
    'name': name,
    'position': position,
    'isAdmin': isAdmin,
    'houseLabel': houseLabel,
  };
}

/// Somebody who has asked to join and is waiting for a representative.
class MandaliRequest {
  const MandaliRequest({required this.uid, required this.name});

  final String uid;
  final String name;

  factory MandaliRequest.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      MandaliRequest(
        uid: doc.id,
        name: (doc.data()?['name'] as String?) ?? '',
      );
}

enum SessionStatus {
  upcoming,
  ongoing,
  done;

  static SessionStatus parse(String? v) => switch (v) {
    'ongoing' => SessionStatus.ongoing,
    'done' => SessionStatus.done,
    _ => SessionStatus.upcoming,
  };

  String get wire => name;
}

/// One kirtan occasion.
///
/// [isMandir] is the "line broken" case: instead of the next house in the
/// rotation, the kirtan goes to the temple that week.
class MandaliSession {
  const MandaliSession({
    required this.id,
    required this.scheduledAt,
    required this.venueLabel,
    required this.status,
    required this.isMandir,
    this.hostUid,
    this.note,
    this.durationMinutes = 120,
  });

  final String id;
  final DateTime? scheduledAt;
  final String venueLabel;
  final SessionStatus status;
  final bool isMandir;
  final String? hostUid;
  final String? note;
  final int durationMinutes;

  /// The same kirtan, with its house called what [members] call it now.
  ///
  /// [venueLabel] was copied when the kirtan was planned, so a name corrected
  /// since would stay wrong on the programme for weeks. It is still what is
  /// shown once the host has left the mandali.
  MandaliSession namedFrom(List<MandaliMember>? members) {
    final host = isMandir || hostUid == null
        ? null
        : members?.where((m) => m.uid == hostUid).firstOrNull;
    if (host == null || host.venue == venueLabel) return this;
    return MandaliSession(
      id: id,
      scheduledAt: scheduledAt,
      venueLabel: host.venue,
      status: status,
      isMandir: isMandir,
      hostUid: hostUid,
      note: note,
      durationMinutes: durationMinutes,
    );
  }

  DateTime? get endsAt => scheduledAt?.add(Duration(minutes: durationMinutes));

  /// Status as it actually is, not as someone remembered to tap.
  ///
  /// The representative sets a time; once that time arrives the kirtan is
  /// under way whether or not anybody marked it so, and once it is over it
  /// is over. A manual 'done' still wins, so a kirtan that ended early can
  /// be closed by hand.
  SessionStatus effectiveStatus([DateTime? now]) {
    if (status == SessionStatus.done) return SessionStatus.done;
    final start = scheduledAt;
    if (start == null) return status;
    final t = now ?? DateTime.now();
    if (endsAt != null && !t.isBefore(endsAt!)) return SessionStatus.done;
    if (!t.isBefore(start)) return SessionStatus.ongoing;
    // Begun early, by hand. Ignoring this made "mark ongoing" do nothing at
    // all until the appointed time came round — by which point the clock had
    // already marked it.
    if (status == SessionStatus.ongoing && _isNear(start, t)) {
      return SessionStatus.ongoing;
    }
    return SessionStatus.upcoming;
  }

  /// Whether "mark ongoing" makes sense yet. Next month's kirtan cannot be
  /// under way, and offering the button for it only invites a mistake.
  bool canStart([DateTime? now]) {
    final start = scheduledAt;
    if (start == null) return true;
    final t = now ?? DateTime.now();
    return effectiveStatus(t) == SessionStatus.upcoming && _isNear(start, t);
  }

  static bool _isNear(DateTime start, DateTime now) =>
      start.difference(now) <= const Duration(hours: 12);

  factory MandaliSession.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    final ts = d['scheduledAt'];
    return MandaliSession(
      id: doc.id,
      scheduledAt: ts is Timestamp ? ts.toDate() : null,
      venueLabel: (d['venueLabel'] as String?) ?? '',
      status: SessionStatus.parse(d['status'] as String?),
      isMandir: (d['isMandir'] as bool?) ?? false,
      hostUid: d['hostUid'] as String?,
      note: d['note'] as String?,
      durationMinutes: (d['durationMinutes'] as num?)?.toInt() ?? 120,
    );
  }

  factory MandaliSession.fromMap(Map map) {
    final d = Map<String, dynamic>.from(map);
    final at = d['scheduledAt'];
    return MandaliSession(
      id: (d['id'] as String?) ?? '',
      scheduledAt: at is int ? DateTime.fromMillisecondsSinceEpoch(at) : null,
      venueLabel: (d['venueLabel'] as String?) ?? '',
      status: SessionStatus.parse(d['status'] as String?),
      isMandir: (d['isMandir'] as bool?) ?? false,
      hostUid: d['hostUid'] as String?,
      note: d['note'] as String?,
      durationMinutes: (d['durationMinutes'] as num?)?.toInt() ?? 120,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'scheduledAt': scheduledAt?.millisecondsSinceEpoch,
    'venueLabel': venueLabel,
    'status': status.wire,
    'isMandir': isMandir,
    'hostUid': hostUid,
    'note': note,
    'durationMinutes': durationMinutes,
  };
}

/// Whether someone is coming to a kirtan.
enum RsvpStatus {
  yes,
  no;

  static RsvpStatus? parse(String? v) => switch (v) {
    'yes' => RsvpStatus.yes,
    'no' => RsvpStatus.no,
    _ => null,
  };

  String get wire => name;
}

/// One person's answer for one kirtan.
///
/// The name is copied in rather than looked up from the member row. The
/// host reads this list on the evening itself, often with no signal, and a
/// list of uids tells them nothing about who is actually coming.
class MandaliRsvp {
  const MandaliRsvp({
    required this.uid,
    required this.name,
    required this.status,
  });

  final String uid;
  final String name;
  final RsvpStatus status;

  factory MandaliRsvp.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return MandaliRsvp(
      uid: doc.id,
      name: (d['name'] as String?) ?? '',
      status: RsvpStatus.parse(d['status'] as String?) ?? RsvpStatus.no,
    );
  }

  factory MandaliRsvp.fromMap(Map map) {
    final d = Map<String, dynamic>.from(map);
    return MandaliRsvp(
      uid: (d['uid'] as String?) ?? '',
      name: (d['name'] as String?) ?? '',
      status: RsvpStatus.parse(d['status'] as String?) ?? RsvpStatus.no,
    );
  }

  Map<String, dynamic> toMap() => {
    'uid': uid,
    'name': name,
    'status': status.wire,
  };
}
