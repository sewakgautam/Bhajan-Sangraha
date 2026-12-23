import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'hive_service.dart';

/// Thrown when something needs an identity, this device has a real account,
/// and that account's session is not available right now.
///
/// Deliberately not answered with an anonymous identity — see
/// [IdentityGuard.requireIdentity]. The caller should ask the person to sign
/// in again, which restores the same uid and loses nothing.
class SessionLostException implements Exception {
  const SessionLostException(this.email);

  /// The account this device was last signed in to, for the message shown to
  /// the person. Null if it was never recorded.
  final String? email;

  @override
  String toString() =>
      'SessionLostException';
}

/// Guards the one call in this app that can destroy an account: a bare
/// `signInAnonymously()`.
///
/// `FirebaseAuth.currentUser == null` reads the same in three situations
/// that could not be more different:
///
///  1. a fresh install that has never had any identity;
///  2. a session Firebase has not finished restoring from disk yet;
///  3. a session that was lost — a revoked or rejected refresh token, or
///     the Keystore key behind the encrypted auth store going away.
///
/// Only the first may be answered by creating an anonymous identity, because
/// `signInAnonymously()` PERSISTS the new uid over the slot the real account
/// lived in, process-wide and on disk. Once it has run there is no way back
/// without the person signing in again, and until they do: [AuthService]
/// `hasAccount` is false, bookmarks keyed to `accountUid` are unreachable,
/// and mandali membership — the member row, the position in the kirtan line,
/// representative rights — is keyed to a uid that is not theirs. A momentary
/// auth failure becomes a permanent logout.
///
/// Two checks keep cases 2 and 3 away from that call.
///
/// **Wait for the restore.** `authStateChanges()` yields `currentUser`
/// synchronously as its first event, so awaiting `.first` returns the very
/// null that is in question; a restore, if one is coming, arrives on a later
/// event. Hence [restoredUser] skips one.
///
/// **Ask whether there is an account to lose.** [HiveService] records
/// `user_uid` on every Google sign-in and clears it only in
/// `AuthService.signOut()`, so it is this device's own answer to "was
/// somebody signed in here?" — and, unlike Firebase's Dart-side state, it is
/// readable from a Workmanager isolate, which is where the damage is most
/// likely to be done: the kirtan refresh runs every six hours in an isolate
/// that initialises Firebase from scratch and has historically seen no
/// signed-in user at all (see MandaliReminderService.sync).
class IdentityGuard {
  IdentityGuard._();
  static final IdentityGuard instance = IdentityGuard._();

  /// How long to let Firebase restore a persisted session before concluding
  /// there is none. Generous on purpose: being wrong in the impatient
  /// direction costs somebody their account, being wrong in this one costs a
  /// few seconds of a background job nobody is watching.
  static const Duration restoreWindow = Duration(seconds: 8);

  /// True when a real account signed in on this device and never signed out.
  bool get hadAccountOnThisDevice => lastAccountUid() != null;

  /// The uid of that account, or null if there is no record.
  String? lastAccountUid() {
    try {
      final uid = HiveService.instance.getUserUid();
      return (uid != null && uid.isNotEmpty) ? uid : null;
    } catch (_) {
      // Hive not open. Both callers initialise it first, so this is a
      // should-not-happen; treat it as "no record" rather than blocking a
      // genuine fresh install from ever being counted.
      return null;
    }
  }

  String? get lastAccountEmail {
    try {
      return HiveService.instance.getUserEmail();
    } catch (_) {
      return null;
    }
  }

  /// The identity this launch or isolate starts with, once Firebase has had
  /// a chance to restore it from disk.
  ///
  /// Returns immediately when there already is one; only a null waits.
  Future<User?> restoredUser({Duration within = restoreWindow}) async {
    final present = FirebaseAuth.instance.currentUser;
    if (present != null) return present;
    try {
      return await FirebaseAuth.instance
          .authStateChanges()
          // The first event is the null we just read; a restore comes later.
          .skip(1)
          .firstWhere((user) => user != null)
          .timeout(within);
    } on TimeoutException {
      return FirebaseAuth.instance.currentUser;
    } on StateError {
      // The stream ended without ever producing a user.
      return FirebaseAuth.instance.currentUser;
    }
  }

  /// The device's uid, creating an anonymous identity only if the device
  /// genuinely has none. Returns null instead of overwriting an account
  /// whose session is merely missing.
  ///
  /// For background and bookkeeping work, which should do nothing at all
  /// rather than force the issue.
  Future<String?> ensureIdentity() async {
    final user = await restoredUser();
    if (user != null) return user.uid;

    final uid = lastAccountUid();
    if (uid != null) {
      debugPrint(
        // Without saying which: debugPrint prints in release builds too, and
        // the device log is no place for somebody's email address.
        '[IdentityGuard] no session, but this device has an account — '
        'refusing to create an anonymous identity over it',
      );
      return null;
    }

    final cred = await FirebaseAuth.instance.signInAnonymously();
    return cred.user?.uid;
  }

  /// As [ensureIdentity], but for work the person is waiting on, which needs
  /// a uid to proceed at all.
  ///
  /// Throws [SessionLostException] rather than returning null, so the caller
  /// can say what went wrong instead of acting as somebody new.
  Future<String> requireIdentity() async {
    final uid = await ensureIdentity();
    if (uid == null) throw SessionLostException(lastAccountEmail);
    return uid;
  }
}
