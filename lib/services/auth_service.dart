import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:google_sign_in/google_sign_in.dart';

import 'bookmark_service.dart';
import 'identity_transfer.dart';
import 'mandali_reminder_service.dart';
import 'hive_service.dart';

/// What signing in with Google did to the Firebase identity.
enum SignInOutcome {
  /// The account picker was dismissed.
  cancelled,

  /// A plain sign-in; there was no anonymous identity to keep.
  signedIn,

  /// The anonymous identity was upgraded and KEPT its uid, so mandali
  /// membership written against it still belongs to this person.
  linked,

  /// The Google account already existed as its own Firebase user, so the
  /// two uids could not merge and the anonymous one is gone. Its mandali
  /// membership — the member row, the position in the line, representative
  /// rights, kirtan rsvps — has been moved onto the account that remains,
  /// so nothing was lost with it. See [IdentityTransfer].
  transferred,

  /// As [transferred], but the move itself did not go through — almost
  /// always because the connection dropped part way. Nothing was deleted:
  /// the membership is still under the old uid and the device will finish
  /// the move on a later launch.
  transferPending,

  /// No usable connection. Nothing was changed.
  offline,
}

class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  final fb.FirebaseAuth _auth = fb.FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn(scopes: ['email']);

  fb.User? get currentUser => _auth.currentUser;

  /// Signed in to a real account, as opposed to the anonymous identity the
  /// mandali feature creates.
  ///
  /// Anonymous users are signed in as far as Firebase is concerned, which
  /// is why the account panel has to ask this rather than check for null:
  /// it was offering "Sign out" to people who had no account, and signing
  /// out would have thrown away the only thing their mandali membership is
  /// keyed to.
  bool get hasAccount {
    final u = _auth.currentUser;
    return u != null && !u.isAnonymous;
  }

  bool get isAnonymous => _auth.currentUser?.isAnonymous ?? false;

  /// The uid that owns bookmarks and synced preferences, or null when there
  /// is no real account.
  ///
  /// Not `currentUser?.uid`: that is also set for the anonymous identity the
  /// mandali feature creates, so bookmarks were being written under an
  /// account the person can never sign back into, and the sign-in prompt
  /// never appeared because something was already "signed in".
  String? get accountUid => hasAccount ? _auth.currentUser!.uid : null;

  Stream<fb.User?> get authStateChanges => _auth.authStateChanges();

  ValueNotifier<fb.User?>? _userNotifier;

  /// One listenable for every piece of UI that shows who is signed in.
  ///
  /// Screens used to read [currentUser] straight out of `build()`, which
  /// cannot notice anything: not a sign-in, not a sign-out, and not a
  /// session Firebase restores a moment after the first frame. The account
  /// panel simply kept saying whatever happened to be true when it was
  /// built, so a slow restore showed "Sign In" to somebody who was signed
  /// in, and stayed that way until some unrelated rebuild.
  ///
  /// `userChanges()` rather than [authStateChanges] so a changed display
  /// name or photo lands too. Lazy: the first widget to watch it opens the
  /// subscription, which keeps Firebase untouched in tests and in the
  /// background isolate, where nothing watches anything.
  ValueListenable<fb.User?> get userListenable {
    final existing = _userNotifier;
    if (existing != null) return existing;
    final notifier = ValueNotifier<fb.User?>(_auth.currentUser);
    _auth.userChanges().listen((user) => notifier.value = user);
    return _userNotifier = notifier;
  }

  Future<({fb.User? user, SignInOutcome outcome})>? _signInInFlight;

  /// Returns the signed-in user, or null if the user cancelled the
  /// Google account picker. Throws on a real failure (network, etc.) —
  /// the caller is responsible for showing a snackbar.
  ///
  /// google_sign_in throws `sign_in_already_in_progress` if `signIn()` is
  /// called again before a prior call has finished — easy to trigger with a
  /// quick double-tap on the Sign In button, since nothing disables it while
  /// the native account picker is loading. That second call would fail
  /// immediately and show an error snackbar moments before the first call
  /// succeeds, flashing "Sign-in failed" right before "Signed in". Instead
  /// of starting a second native flow, concurrent callers share the one
  /// already in flight.
  /// The plain version, for the bookmark prompts.
  ///
  /// Returns null for anything that is not a completed sign-in. It also
  /// drops a pending account switch rather than leaving the credential
  /// sitting there: the choice it represents can only be put properly to
  /// someone in Settings, where there is room to say what it costs, and a
  /// credential left behind here would attach itself to that later
  /// decision.
  Future<fb.User?> signInWithGoogle() async =>
      (await signInWithGoogleDetailed()).user;

  /// As [signInWithGoogle], but says what happened to the uid.
  ///
  /// This matters because mandali membership is keyed to the uid. A member
  /// row lives at `mandalis/{id}/members/{uid}` and `admins` holds uids, so
  /// a uid that changes under someone silently detaches them from their
  /// group — they stay in the list under their village name, can no longer
  /// edit their own row, and if they were the representative the mandali
  /// loses its admin.
  Future<({fb.User? user, SignInOutcome outcome})> signInWithGoogleDetailed() {
    return _signInInFlight ??= _signInWithGoogleOnce().whenComplete(
      () => _signInInFlight = null,
    );
  }

  Future<({fb.User? user, SignInOutcome outcome})>
  _signInWithGoogleOnce() async {
    final GoogleSignInAuthentication googleAuth;
    try {
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        return (user: null, outcome: SignInOutcome.cancelled);
      }
      googleAuth = await googleUser.authentication;
    } on PlatformException catch (e) {
      // With no connection this is the step that fails, before Firebase is
      // ever asked, so the offline message below was hardly ever reached.
      if (e.code == GoogleSignIn.kNetworkError) {
        return (user: null, outcome: SignInOutcome.offline);
      }
      if (e.code == GoogleSignIn.kSignInCanceledError) {
        return (user: null, outcome: SignInOutcome.cancelled);
      }
      rethrow;
    }
    final credential = fb.GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    final existing = _auth.currentUser;
    fb.User? user;
    var outcome = SignInOutcome.signedIn;

    if (existing != null && existing.isAnonymous) {
      // Upgrade the anonymous identity in place. linkWithCredential keeps
      // the uid, so everything already written against it — mandali
      // membership, admin rights — stays attached to the same person.
      try {
        final cred = await existing.linkWithCredential(credential);
        user = cred.user;
        outcome = SignInOutcome.linked;
      } on fb.FirebaseAuthException catch (e) {
        if (_isOffline(e)) {
          return (user: null, outcome: SignInOutcome.offline);
        }
        // The Google account is already a Firebase user of its own, so the
        // two identities cannot merge. Going ahead means abandoning the
        // anonymous uid — the mandali member row written against it stays
        // in the group under this person's village name with nobody able
        // to edit it, and if they were the representative the group loses
        // its admin. That is not something to do and then mention: the
        // credential is held and the caller asks first.
        if (e.code == 'credential-already-in-use' ||
            e.code == 'email-already-in-use' ||
            e.code == 'provider-already-linked') {
          // The uid cannot be kept, but everything keyed to it can move.
          // The token has to be minted HERE, while this device is still
          // authenticated as the anonymous uid — a moment later it will
          // have no way to prove it ever was.
          final prepared = await IdentityTransfer.instance.prepare();
          final cred = await _auth.signInWithCredential(credential);
          user = cred.user;
          // Recorded before the move, which can take a while: from here on
          // this phone has an account, whatever happens to the app next.
          await _rememberSession(user);
          final moved = prepared && await IdentityTransfer.instance.claim();
          outcome = moved
              ? SignInOutcome.transferred
              : SignInOutcome.transferPending;
        } else {
          rethrow;
        }
      }
    } else {
      try {
        final cred = await _auth.signInWithCredential(credential);
        user = cred.user;
      } on fb.FirebaseAuthException catch (e) {
        if (_isOffline(e)) {
          return (user: null, outcome: SignInOutcome.offline);
        }
        rethrow;
      }
    }

    await _rememberSession(user);
    return (user: user, outcome: outcome);
  }

  Future<void> _rememberSession(fb.User? user) async {
    if (user == null) return;
    await HiveService.instance.setUserSession(
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
    );
  }

  /// Firebase reports every DNS and socket failure under one code. The log
  /// from a phone with no connection is pages of
  /// "Unable to resolve host firestore.googleapis.com", and the app used to
  /// answer all of that with "Sign-in failed", which sounds like the
  /// account is wrong rather than the connection.
  static bool _isOffline(fb.FirebaseAuthException e) =>
      e.code == 'network-request-failed';

  /// [forget] also withdraws the permission the app was given on the Google
  /// account, for an account that has been deleted.
  Future<void> signOut({bool forget = false}) async {
    BookmarkService.instance.clearInMemoryCache();
    try {
      await (forget ? _googleSignIn.disconnect() : _googleSignIn.signOut())
          .timeout(const Duration(seconds: 5));
    } catch (e) {
      // Only makes Google forget which account to offer next time. It must
      // not stop the sign-out that matters, which is the next line.
      debugPrint('Google sign-out failed: $e');
    }
    await _auth.signOut();
    await HiveService.instance.clearUserSession();
    // Kirtan reminders were scheduled for the mandalis of the account that
    // just left. They are local alarms on this phone and would keep firing
    // for a group the device is no longer signed in to.
    //
    // cancelAllReminders, not sync: sync signs in first, which would hand
    // the device a new anonymous account as a side effect of signing out.
    try {
      await MandaliReminderService.instance.cancelAllReminders();
    } catch (_) {
      // Never let a reminder problem block signing out.
    }
  }
}
