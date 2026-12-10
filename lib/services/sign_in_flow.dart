import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import 'auth_service.dart';
import 'bookmark_service.dart';
import 'prefs_service.dart';

/// Signs in with Google from one of the prompts, and says what happened.
///
/// Every screen but Settings used to call [AuthService.signInWithGoogle]
/// directly, which returns null for three different things — the picker was
/// dismissed, the phone is offline, and "that Google account already exists
/// as its own identity" — and every one of those callers treated null as
/// "cancelled" and showed nothing at all. So tapping Sign In, picking an
/// account and having absolutely nothing happen was reachable from the home
/// banner, the bookmarks screen and the bookmark button in a text, and for
/// anyone whose Google account is already a separate Firebase user it
/// happened every single time, with no way to tell it from a dead button.
///
/// The account-switch choice is deliberately NOT offered here: it costs the
/// person their mandali, and that can only be put to them somewhere with
/// room to explain it. This points them at Settings instead of dropping it.
///
/// Returns the signed-in user, or null if nothing changed. Also reconciles
/// bookmarks and synced font size, which all three callers were repeating.
Future<fb.User?> signInAndReport(BuildContext context) async {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);

  void say(String message) =>
      messenger.showSnackBar(SnackBar(content: Text(message)));

  try {
    final result = await AuthService.instance.signInWithGoogleDetailed();

    switch (result.outcome) {
      case SignInOutcome.cancelled:
        return null;
      case SignInOutcome.offline:
        say(l10n.signInOffline);
        return null;
      case SignInOutcome.needsAccountSwitch:
        // Not ours to decide, and not ours to leave hanging either.
        AuthService.instance.cancelPendingAccountSwitch();
        say(l10n.signInUseSettings);
        return null;
      case SignInOutcome.signedIn:
      case SignInOutcome.linked:
      case SignInOutcome.switchedAccount:
        break;
    }

    final user = result.user;
    if (user == null) return null;

    await BookmarkService.instance.reconcile(user.uid);
    await PrefsService.instance.syncFontSizeOnSignIn(user.uid);

    say(
      result.outcome == SignInOutcome.linked
          ? l10n.settingsLinked
          : l10n.signedInAndSynced(user.displayName ?? ''),
    );
    return user;
  } catch (_) {
    say(l10n.signInFailed);
    return null;
  }
}
