import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

import '../firebase_options.dart';
import 'hive_service.dart';
import 'mandali_reminder_service.dart';

/// Periodic background refresh of the kirtan reminders.
///
/// The reminders themselves are local alarms, already on the device, so they
/// fire without this. What this buys is freshness: when the representative
/// moves a kirtan to the mandir or fills in the next eight weeks, phones that
/// nobody has opened still pick the change up and re-schedule.
const String mandaliRefreshTask = 'mandali-refresh-reminders';

/// Workmanager runs this in its own isolate with no app state, so everything
/// the work touches — Firebase, Hive — has to be initialised here from
/// scratch. Must stay a top-level function annotated for AOT retention, or
/// it is tree-shaken out of the release build and the job silently never
/// runs.
@pragma('vm:entry-point')
void mandaliCallbackDispatcher() {
  Workmanager().executeTask((task, _) async {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      // Which mandalis this device belongs to is Hive-local, so the box has
      // to be open before the sync can read it.
      await HiveService.instance.init();
      final n = await MandaliReminderService.instance.sync();
      debugPrint('mandali background refresh: $n reminders scheduled');
      return true;
    } catch (e) {
      debugPrint('mandali background refresh failed: $e');
      // Returning false asks Workmanager to retry with backoff, which is
      // right for a transient network failure.
      return false;
    }
  });
}

class MandaliBackground {
  MandaliBackground._();
  static final MandaliBackground instance = MandaliBackground._();

  Future<void> start() async {
    try {
      await Workmanager().initialize(mandaliCallbackDispatcher);
      await Workmanager().registerPeriodicTask(
        mandaliRefreshTask,
        mandaliRefreshTask,
        // Android's floor is 15 minutes, but it batches aggressively and a
        // kirtan schedule does not change by the minute. Six hours keeps the
        // data fresh enough while barely touching the battery.
        frequency: const Duration(hours: 6),
        initialDelay: const Duration(minutes: 30),
        constraints: Constraints(
          networkType: NetworkType.connected,
          requiresBatteryNotLow: true,
        ),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
        backoffPolicy: BackoffPolicy.exponential,
      );
    } catch (e) {
      // A device that refuses background work should still get the reminders
      // scheduled when the app is opened, so this is not fatal.
      debugPrint('Could not register mandali background refresh: $e');
    }
  }
}
