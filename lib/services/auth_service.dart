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

  /// The Google account already existed as a separate Firebase user, so the
  /// anonymous uid had to be abandoned. Anything keyed to it — a mandali
  /// member row, admin rights — is no longer reachable by this person.
  switchedAccount,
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
        // The Google account is already a Firebase user of its own, so the
        // two identities cannot merge. Signing in abandons the anonymous
        // uid, which is a real loss, so the caller is told.
        if (e.code == 'credential-already-in-use' ||
            e.code == 'email-already-in-use' ||
            e.code == 'provider-already-linked') {
          final cred = await _auth.signInWithCredential(credential);
          user = cred.user;
          outcome = SignInOutcome.switchedAccount;
        } else {
          rethrow;
        }
      }
    } else {
      final cred = await _auth.signInWithCredential(credential);
      user = cred.user;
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
