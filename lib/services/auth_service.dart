import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:google_sign_in/google_sign_in.dart';

import 'bookmark_service.dart';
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

  /// The Google account already exists as its own Firebase user, so the two
  /// identities cannot merge. NOTHING has been changed: the anonymous
  /// session is still in place, because going ahead costs this person their
  /// mandali and that is theirs to decide. Ask, then call
  /// [switchToPendingGoogleAccount].
  needsAccountSwitch,

  /// They were asked, and said yes. The anonymous uid is gone, and with it
  /// the mandali member row and any representative rights keyed to it.
  switchedAccount,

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
  Future<fb.User?> signInWithGoogle() async {
    final result = await signInWithGoogleDetailed();
    if (result.outcome == SignInOutcome.needsAccountSwitch) {
      cancelPendingAccountSwitch();
    }
    return result.user;
  }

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
    _pendingCredential = null;
    final googleUser = await _googleSignIn.signIn();
    if (googleUser == null) {
      return (user: null, outcome: SignInOutcome.cancelled);
    }

    final googleAuth = await googleUser.authentication;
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
          _pendingCredential = credential;
          return (user: null, outcome: SignInOutcome.needsAccountSwitch);
        }
        rethrow;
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

    if (user != null) {
      await HiveService.instance.setUserSession(
        uid: user.uid,
        email: user.email,
        displayName: user.displayName,
      );
    }
    return (user: user, outcome: outcome);
  }

  /// Held between [signInWithGoogleDetailed] returning
  /// [SignInOutcome.needsAccountSwitch] and the user answering. Dropped as
  /// soon as it is used or the next sign-in starts, so a stale credential
  /// can never be applied to a later decision.
  fb.AuthCredential? _pendingCredential;

  bool get hasPendingAccountSwitch => _pendingCredential != null;

  void cancelPendingAccountSwitch() => _pendingCredential = null;

  /// Signs in to the existing Google account, abandoning the anonymous one.
  ///
  /// Only call this once the person has been told what it costs them.
  Future<fb.User?> switchToPendingGoogleAccount() async {
    final credential = _pendingCredential;
    if (credential == null) return null;
    _pendingCredential = null;
    final cred = await _auth.signInWithCredential(credential);
    final user = cred.user;
    if (user != null) {
      await HiveService.instance.setUserSession(
        uid: user.uid,
        email: user.email,
        displayName: user.displayName,
      );
    }
    return user;
  }

  /// Firebase reports every DNS and socket failure under one code. The log
  /// from a phone with no connection is pages of
  /// "Unable to resolve host firestore.googleapis.com", and the app used to
  /// answer all of that with "Sign-in failed", which sounds like the
  /// account is wrong rather than the connection.
  static bool _isOffline(fb.FirebaseAuthException e) =>
      e.code == 'network-request-failed';

  Future<void> signOut() async {
    BookmarkService.instance.clearInMemoryCache();
    await _googleSignIn.signOut();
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
