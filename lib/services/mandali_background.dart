import 'dart:async';
import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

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
      // Before touching Hive. Its files must only be open in one isolate at
      // a time: two would each append at the position they remember, and the
      // box this one opens holds who is signed in and which mandalis they
      // are in. If the app is alive it does the refresh itself.
      if (await _askRunningApp()) return true;

      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      // Which mandalis this device belongs to is Hive-local, so the box has
      // to be open before the sync can read it.
      await HiveService.instance.init();
      final n = await MandaliReminderService.instance.sync(
        inBackground: true,
      );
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

const _appPortName = 'bhajan_sangraha.app';

/// Asks the app to refresh its own reminders, if it is running in this
/// process. False when it is not, and this isolate should do the work.
Future<bool> _askRunningApp() async {
  final app = IsolateNameServer.lookupPortByName(_appPortName);
  if (app == null) return false;
  final reply = ReceivePort();
  final heard = Completer<bool>();
  final finished = Completer<void>();
  reply.listen((message) {
    if (!heard.isCompleted) heard.complete(true);
    if (message == 'done' && !finished.isCompleted) finished.complete();
  });
  app.send(reply.sendPort);
  try {
    // The name can outlive the app's isolate, so silence means it has gone.
    final alive = await heard.future.timeout(
      const Duration(seconds: 3),
      onTimeout: () => false,
    );
    if (!alive) return false;
    await finished.future.timeout(
      const Duration(seconds: 90),
      onTimeout: () {},
    );
    return true;
  } finally {
    reply.close();
  }
}

class MandaliBackground {
  MandaliBackground._();
  static final MandaliBackground instance = MandaliBackground._();

  ReceivePort? _port;

  /// Lets a background refresh find the running app. Called once, before the
  /// app opens Hive.
  void answerForApp() {
    if (_port != null) return;
    final port = _port = ReceivePort();
    IsolateNameServer.removePortNameMapping(_appPortName);
    IsolateNameServer.registerPortWithName(port.sendPort, _appPortName);
    port.listen((message) async {
      if (message is! SendPort) return;
      message.send('here');
      try {
        await _ready.future;
        await MandaliReminderService.instance.sync(inBackground: true);
      } catch (e) {
        debugPrint('mandali refresh in the app failed: $e');
      }
      message.send('done');
    });
  }

  final _ready = Completer<void>();

  /// Hive and Firebase are up, so a refresh may be answered.
  void appReady() {
    if (!_ready.isCompleted) _ready.complete();
  }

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
