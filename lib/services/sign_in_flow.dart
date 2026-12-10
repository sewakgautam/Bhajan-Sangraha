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
/// A Google account that already exists as its own Firebase identity is no
/// longer a dead end or a question: the anonymous uid's mandali membership
/// is carried across to it. See [IdentityTransfer].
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
      case SignInOutcome.signedIn:
      case SignInOutcome.linked:
      case SignInOutcome.transferred:
      case SignInOutcome.transferPending:
        break;
    }

    final user = result.user;
    if (user == null) return null;

    await BookmarkService.instance.reconcile(user.uid);
    await PrefsService.instance.syncFontSizeOnSignIn(user.uid);

    say(switch (result.outcome) {
      SignInOutcome.linked => l10n.settingsLinked,
      SignInOutcome.transferred => l10n.settingsTransferred,
      SignInOutcome.transferPending => l10n.settingsTransferPending,
      _ => l10n.signedInAndSynced(user.displayName ?? ''),
    });
    return user;
  } catch (_) {
    say(l10n.signInFailed);
    return null;
  }
}
