import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_update/in_app_update.dart';

import '../l10n/app_localizations.dart';
import '../services/update_service.dart';

/// Offers the new version through Play's own in-app update flow.
///
/// The whole of updating, now: none of it is ours to design. Play knows
/// what version is live, shows its own consent sheet, and downloads the
/// update inside the app. There is no version number to publish anywhere,
/// no dialog of our own to keep translated, and nothing to remember at
/// release time.
///
/// A *flexible* update, not an immediate one: the download happens in the
/// background while the bhajan being read stays on screen. Nobody should be
/// made to sit through a progress bar to finish an aarti.
///
/// Returns whether Play was given the chance to ask, so the caller can keep
/// from stacking another prompt on top of it in the same launch.
Future<bool> maybeShowUpdatePrompt(BuildContext context) async {
  // Play Core is Android-only; everywhere else this is a no-op rather than
  // a MissingPluginException.
  if (defaultTargetPlatform != TargetPlatform.android) return false;

  final service = UpdateService.instance;
  final AppUpdateInfo info;
  try {
    info = await InAppUpdate.checkForUpdate();
  } catch (_) {
    // No Play Store, a sideloaded or debug build, or Play simply could not
    // answer. None of that is the user's problem: say nothing.
    return false;
  }

  if (info.updateAvailability != UpdateAvailability.updateAvailable) {
    return false;
  }
  if (!info.flexibleUpdateAllowed) return false;
  if (!service.shouldOfferPlayUpdate(info.availableVersionCode)) return false;

  // Recorded before Play is asked, not after: if the app is killed while
  // its sheet is up, the throttle must still have moved on.
  await service.markPlayPrompted(info.availableVersionCode);

  final AppUpdateResult result;
  try {
    // Play shows the consent sheet here, then downloads. Completes when the
    // download has finished -- which may be minutes later, with the app in
    // normal use throughout.
    result = await InAppUpdate.startFlexibleUpdate();
  } catch (_) {
    return true;
  }
  if (result != AppUpdateResult.success) return true;
  if (!context.mounted) return true;

  // Downloaded, not installed. Installing restarts the app, so it is
  // offered rather than done: an unanswered update installs itself the next
  // time the app is closed anyway.
  final l10n = AppLocalizations.of(context)!;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(l10n.updateReady),
      duration: const Duration(seconds: 10),
      action: SnackBarAction(
        label: l10n.updateInstall,
        onPressed: () => InAppUpdate.completeFlexibleUpdate(),
      ),
    ),
  );
  return true;
}
