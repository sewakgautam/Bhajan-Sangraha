import 'dart:async';
import 'dart:io' show Platform;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'hive_service.dart';
import 'identity_guard.dart';

/// How many installs there are, how many are still opening the app, and
/// which parts of it get used.
///
/// Modelled on Krishipatro's tracker, and writes the same two documents so
/// the OneLabs panel can read all the apps the same way:
///
///   user_activity/{uid}                     one per install
///   user_activity_daily/{uid}_{YYYY-MM-DD}  per Nepal-time day
///
/// and two more that only this app has, because only this app has a corpus
/// worth ranking:
///
///   bhajan_stats/{bhajanId}                 lifetime reads of one bhajan
///   bhajan_reads_daily/{YYYY-MM-DD}_{0-9}   that day's reads, sharded
///
/// ## Why this exists
///
/// There was no activity data at all. The dashboard was inferring "active
/// users" from Firebase Auth's lastSignInTime, which is when Auth last
/// issued a token — not when anybody opened the app — and which only
/// exists for the minority who sign in. The numbers were not trustworthy
/// and should not have been shown as though they were.
///
/// ## Identity
///
/// Bhajan Sangraha is usable without an account and most people never make
/// one, so there was nothing to key an install to. [ensureIdentity] signs
/// the device in anonymously at startup, which gives every install a stable
/// uid the security rules can scope a write to. Signing in with Google
/// later LINKS to that same uid (see AuthService), so an install's history
/// survives getting an account.
///
/// ## What is recorded
///
/// Counts and a heartbeat. Which features were used, how many times, on
/// what app version and platform. Never what was searched for or
/// bookmarked — see BhajanFeatures.
///
/// Which bhajan was read IS counted, but only in aggregate: the count goes
/// on the bhajan, in `bhajan_stats/{bhajanId}`, with no uid on it and
/// nothing on the install's own row. So the panel can say "this bhajan has
/// been read 2,400 times" and can never say "this person read it" — the
/// first is what tells us which 433 texts are worth the editing effort,
/// and the second is nobody's business. The cost of that choice is that
/// "how many different people read it" is not answerable; a per-install
/// map would answer it and is deliberately not written.
///
/// A read is not an open. [trackBhajanRead] is called by the detail screen
/// after the reader has stayed on one bhajan for [readAfter]; swiping past
/// six of them to reach the seventh counts the seventh. Without that the
/// most-read list would mostly rank whatever sits next to a popular entry.
///
/// Push: the install's FCM token and notification permission are written to
/// its own row so the panel can reach one device — the same mechanism
/// Krishipatro's admin uses. The token moves to whichever account most
/// recently registered it (`fcm_token_updated_at`), so a handed-down phone
/// does not deliver one person's message to another.
///
/// ## Cost
///
/// Screen opens are counted in memory and flushed as one batched write at
/// most every two minutes while the app is in use, and once on pause. A
/// session is a couple of writes, not one per tap. Every failure is
/// swallowed: tracking must never be why the app misbehaves.
class UsageTracker with WidgetsBindingObserver {
  UsageTracker._();
  static final UsageTracker instance = UsageTracker._();

  static void track(String feature) => instance._track(feature);

  /// One read of one bhajan. See the class comment: aggregate only, and
  /// only once the reader has actually stayed on it.
  static void trackBhajanRead(String bhajanId) =>
      instance._trackBhajanRead(bhajanId);

  /// How long a bhajan has to be on screen before it counts as read.
  static const readAfter = Duration(seconds: 3);

  static const _flushEvery = Duration(minutes: 2);
  static const _heartbeatEvery = Duration(minutes: 5);
  static const _newSessionAfter = Duration(minutes: 30);
  // Both of these are "have we already written this once" flags, kept on
  // the device. That makes them wrong whenever the collection is cleared
  // server-side: the phone still believes it has reported its first-seen
  // date and its push token, so it never sends them again and the panel
  // shows an install with neither.
  //
  // The counters were wiped on 2026-12-08 to start them from a known zero,
  // so both keys carry a suffix: every install reports its first-seen date
  // and its token once more, and a future wipe needs the same bump. The old
  // keys are left in the box — three bytes, and clearing them would mean
  // another migration.
  static const _firstSeenKey = 'usage_first_seen_v2_';
  static const _tokenPairKey = 'usage_fcm_uid_token_v2';

  /// `bhajan_reads_daily` is one document per day, which every install on
  /// earth would be incrementing at once — and a Firestore document takes
  /// about one write a second before it starts rejecting them. Ten shards
  /// per day lift that ceiling tenfold for the cost of nine extra reads a
  /// day on the panel, which reads all ten and adds them up.
  static const _readShards = 10;

  /// A guard, not a limit anybody reaches: one batch holds 500 writes, and
  /// the three activity/daily writes share it.
  static const _maxBhajansPerFlush = 400;

  final Map<String, int> _pending = {};
  final Map<String, int> _bhajanReads = {};
  bool _started = false;

  /// While true nothing is sent. Set while the account is being deleted, and
  /// anything counted meanwhile goes with it.
  bool _held = false;
  set held(bool value) {
    _held = value;
    _pending.clear();
    _bhajanReads.clear();
  }

  bool _sessionPending = true;
  DateTime? _pausedAt;
  DateTime _lastWrite = DateTime.fromMillisecondsSinceEpoch(0);
  String _appVersion = '';
  String? _fcmToken;
  String? _permission;
  Timer? _timer;

  /// Signs the device in anonymously if it has no identity yet.
  ///
  /// Separate from [start] so the caller can decide whether an install that
  /// has never signed in should get an anonymous uid. It should: without
  /// one there is no way to count installs at all, and no way for the rules
  /// to confine a write to the device that made it.
  Future<String?> ensureIdentity() async {
    try {
      // Through IdentityGuard, never signInAnonymously() directly: a null
      // currentUser here can also mean a session still being restored or
      // one that was lost, and minting an anonymous uid in either case
      // overwrites the real account for good. Counting installs is not
      // worth somebody's account.
      return await IdentityGuard.instance.ensureIdentity();
    } catch (e) {
      // Offline on first launch. The next start() picks it up.
      debugPrint('[Usage] anonymous sign-in failed: $e');
      return null;
    }
  }

  /// Call once after Firebase.initializeApp(). Never awaited by callers.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => _tick());

    try {
      final info = await PackageInfo.fromPlatform();
      _appVersion = '${info.version}+${info.buildNumber}';
    } catch (_) {}

    await ensureIdentity();

    // Linking an anonymous account to Google keeps the uid, but signing in
    // to a different one does not — either way the next flush should write
    // against whoever is current.
    FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        _sessionPending = true;
        unawaited(_refreshPushState().then((_) => _flush(force: true)));
      }
    });

    // A rotated token that nobody records is a device the panel still
    // thinks it can reach and cannot.
    FirebaseMessaging.instance.onTokenRefresh.listen((token) {
      _fcmToken = token;
      unawaited(_flush(force: true));
    });

    _track('app_open');
    unawaited(_refreshPushState().then((_) => _flush(force: true)));
  }

  void _track(String feature) {
    _pending[feature] = (_pending[feature] ?? 0) + 1;
  }

  void _trackBhajanRead(String bhajanId) {
    if (bhajanId.isEmpty) return;
    if (_bhajanReads.length >= _maxBhajansPerFlush &&
        !_bhajanReads.containsKey(bhajanId)) {
      unawaited(_flush(force: true));
      return;
    }
    _bhajanReads[bhajanId] = (_bhajanReads[bhajanId] ?? 0) + 1;
  }

  /// Whether this install can be sent a notification, and the token to send
  /// it to. Re-read on resume as well as at startup: permission is often
  /// granted from system settings with the app in the background, and until
  /// it is, iOS has no token to give.
  Future<void> _refreshPushState() async {
    try {
      final settings = await FirebaseMessaging.instance
          .getNotificationSettings()
          .timeout(const Duration(seconds: 5));
      _permission = switch (settings.authorizationStatus) {
        AuthorizationStatus.authorized => 'granted',
        AuthorizationStatus.provisional => 'provisional',
        AuthorizationStatus.denied => 'denied',
        AuthorizationStatus.notDetermined => 'not_determined',
      };
      // On iOS getToken() throws until APNs has issued a device token,
      // which only happens once permission has been granted.
      if (Platform.isIOS) {
        final apns = await FirebaseMessaging.instance.getAPNSToken().timeout(
          const Duration(seconds: 5),
        );
        if (apns == null) return;
      }
      _fcmToken = await FirebaseMessaging.instance.getToken().timeout(
        const Duration(seconds: 10),
      );
    } catch (e) {
      debugPrint('[Usage] push state refresh failed: $e');
    }
  }

  /// Which of the ten daily shards this install writes to. Stable per
  /// install, so one device's reads always land in the same shard and the
  /// day's total is the sum of all ten.
  int _shardFor(String uid) => uid.hashCode.abs() % _readShards;

  void _tick() {
    if (DateTime.now().difference(_lastWrite) >= _flushEvery) {
      unawaited(_flush());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _pausedAt = DateTime.now();
      unawaited(_flush(force: true));
    } else if (state == AppLifecycleState.resumed) {
      final paused = _pausedAt;
      // Back after half an hour away counts as a new session, which is the
      // same threshold the other apps use so the numbers mean the same.
      if (paused != null &&
          DateTime.now().difference(paused) >= _newSessionAfter) {
        _sessionPending = true;
        _track('app_open');
      }
      _pausedAt = null;
      unawaited(_refreshPushState().then((_) => _flush(force: true)));
    }
  }

  /// Nepal time (UTC+5:45, no DST) day key. Must match nptDateKey() in the
  /// panel, whatever the phone's own timezone is set to — otherwise a
  /// device in another country lands its opens on the wrong day.
  static String _nptDayKey() {
    final npt = DateTime.now().toUtc().add(
      const Duration(hours: 5, minutes: 45),
    );
    String two(int n) => n.toString().padLeft(2, '0');
    return '${npt.year}-${two(npt.month)}-${two(npt.day)}';
  }

  Future<void> _flush({bool force = false}) async {
    if (_held) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final now = DateTime.now();
    if (!force &&
        _pending.isEmpty &&
        _bhajanReads.isEmpty &&
        !_sessionPending &&
        now.difference(_lastWrite) < _heartbeatEvery) {
      return;
    }

    // Emptied before the write, not after: a slow or offline commit must
    // not leave the same counts to be sent twice. Firestore's own offline
    // queue still delivers them.
    final counts = Map<String, int>.from(_pending);
    _pending.clear();
    final reads = Map<String, int>.from(_bhajanReads);
    _bhajanReads.clear();
    final newSession = _sessionPending;
    _sessionPending = false;

    try {
      final box = HiveService.instance.metaBox;
      final firstSeenKey = '$_firstSeenKey$uid';
      final firstSeen = box.get(firstSeenKey) != true;

      final token = _fcmToken;
      final pair = token == null ? null : '$uid|$token';
      // fcm_token_updated_at says which account most recently held this
      // device's token — the panel refuses to push to an older holder, so
      // it is only moved when the uid/token pairing actually changes.
      final tokenChanged = pair != null && box.get(_tokenPairKey) != pair;

      final serverNow = FieldValue.serverTimestamp();
      final platform = Platform.isIOS ? 'ios' : 'android';
      final featureIncs = {
        for (final e in counts.entries) e.key: FieldValue.increment(e.value),
      };
      final day = _nptDayKey();
      final db = FirebaseFirestore.instance;
      final batch = db.batch();

      batch.set(db.collection('user_activity_daily').doc('${uid}_$day'), {
        'uid': uid,
        'date': day,
        'last_seen': serverNow,
        'platform': platform,
        'app_version': _appVersion,
        if (newSession) 'sessions': FieldValue.increment(1),
        if (featureIncs.isNotEmpty) 'features': featureIncs,
      }, SetOptions(merge: true));

      batch.set(db.collection('user_activity').doc(uid), {
        'uid': uid,
        'last_active_at': serverNow,
        'signed_in': !(FirebaseAuth.instance.currentUser?.isAnonymous ?? true),
        'platform': platform,
        'app_version': _appVersion,
        'os_version': Platform.operatingSystemVersion,
        'locale': PlatformDispatcher.instance.locale.languageCode,
        // The language chosen in the app, for the few pushes meant for one
        // person rather than for everybody.
        'app_locale': box.get('app_locale', defaultValue: 'ne'),
        if (firstSeen) 'first_seen_at': serverNow,
        if (newSession) 'session_count': FieldValue.increment(1),
        if (featureIncs.isNotEmpty) 'feature_counts': featureIncs,
        if (featureIncs.isNotEmpty)
          'feature_last_used': {for (final k in counts.keys) k: serverNow},
        if (_permission != null) 'notification_permission': _permission,
        if (tokenChanged) 'fcm_token': token,
        if (tokenChanged) 'fcm_token_updated_at': serverNow,
      }, SetOptions(merge: true));

      // ── Per-bhajan reads ────────────────────────────────────────────
      //
      // No uid on either document. One write per bhajan read in this
      // window plus one for the day's shard, which is why reads are
      // buffered rather than sent per tap.
      if (reads.isNotEmpty) {
        for (final e in reads.entries) {
          batch.set(db.collection('bhajan_stats').doc(e.key), {
            // Redundant with the document id, and kept anyway: the
            // security rule checks the two against each other, which is
            // the only field-level check possible on a document whose
            // other two fields are an increment and a server timestamp.
            'bhajan_id': e.key,
            'reads': FieldValue.increment(e.value),
            'last_read_at': serverNow,
          }, SetOptions(merge: true));
        }
        batch.set(
          db
              .collection('bhajan_reads_daily')
              .doc('${day}_${_shardFor(uid)}'),
          {
            'date': day,
            'reads': {
              for (final e in reads.entries) e.key: FieldValue.increment(
                e.value,
              ),
            },
          },
          SetOptions(merge: true),
        );
      }

      _lastWrite = now;
      // Not awaited: offline, commit() only resolves once the server acks,
      // but the write is already safely in the local queue.
      unawaited(
        batch.commit().catchError((Object e) {
          debugPrint('[Usage] flush failed: $e');
        }),
      );
      if (firstSeen) await box.put(firstSeenKey, true);
      if (tokenChanged) await box.put(_tokenPairKey, pair);
    } catch (e) {
      debugPrint('[Usage] flush failed: $e');
    }
  }

  @visibleForTesting
  void disposeForTest() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _started = false;
  }
}
