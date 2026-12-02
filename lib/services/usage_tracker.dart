import 'dart:async';
import 'dart:io' show Platform;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'hive_service.dart';

/// How many installs there are, how many are still opening the app, and
/// which parts of it get used.
///
/// Modelled on Krishipatro's tracker, and writes the same two documents so
/// the OneLabs panel can read all the apps the same way:
///
///   user_activity/{uid}                     one per install
///   user_activity_daily/{uid}_{YYYY-MM-DD}  per Nepal-time day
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
/// what app version and platform. Never what was read, searched for or
/// bookmarked — see BhajanFeatures.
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

  static const _flushEvery = Duration(minutes: 2);
  static const _heartbeatEvery = Duration(minutes: 5);
  static const _newSessionAfter = Duration(minutes: 30);
  static const _firstSeenKey = 'usage_first_seen_';

  final Map<String, int> _pending = {};
  bool _started = false;
  bool _sessionPending = true;
  DateTime? _pausedAt;
  DateTime _lastWrite = DateTime.fromMillisecondsSinceEpoch(0);
  String _appVersion = '';
  Timer? _timer;

  /// Signs the device in anonymously if it has no identity yet.
  ///
  /// Separate from [start] so the caller can decide whether an install that
  /// has never signed in should get an anonymous uid. It should: without
  /// one there is no way to count installs at all, and no way for the rules
  /// to confine a write to the device that made it.
  Future<String?> ensureIdentity() async {
    final existing = FirebaseAuth.instance.currentUser;
    if (existing != null) return existing.uid;
    try {
      final cred = await FirebaseAuth.instance.signInAnonymously();
      return cred.user?.uid;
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
        unawaited(_flush(force: true));
      }
    });

    _track('app_open');
    unawaited(_flush(force: true));
  }

  void _track(String feature) {
    _pending[feature] = (_pending[feature] ?? 0) + 1;
  }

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
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final now = DateTime.now();
    if (!force &&
        _pending.isEmpty &&
        !_sessionPending &&
        now.difference(_lastWrite) < _heartbeatEvery) {
      return;
    }

    // Emptied before the write, not after: a slow or offline commit must
    // not leave the same counts to be sent twice. Firestore's own offline
    // queue still delivers them.
    final counts = Map<String, int>.from(_pending);
    _pending.clear();
    final newSession = _sessionPending;
    _sessionPending = false;

    try {
      final box = HiveService.instance.metaBox;
      final firstSeenKey = '$_firstSeenKey$uid';
      final firstSeen = box.get(firstSeenKey) != true;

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
        if (firstSeen) 'first_seen_at': serverNow,
        if (newSession) 'session_count': FieldValue.increment(1),
        if (featureIncs.isNotEmpty) 'feature_counts': featureIncs,
        if (featureIncs.isNotEmpty)
          'feature_last_used': {for (final k in counts.keys) k: serverNow},
      }, SetOptions(merge: true));

      _lastWrite = now;
      // Not awaited: offline, commit() only resolves once the server acks,
      // but the write is already safely in the local queue.
      unawaited(
        batch.commit().catchError((Object e) {
          debugPrint('[Usage] flush failed: $e');
        }),
      );
      if (firstSeen) await box.put(firstSeenKey, true);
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
