import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
// The 10-year dataset, not `latest_all`: the full IANA database with every
// historical transition and deprecated alias costs 450 KB of compiled Dart
// -- most of the app's own code again -- and all of it is spent on dates
// nobody is scheduling a kirtan for. This keeps every zone, including
// Asia/Kathmandu, with transitions for the decade either side of now.
import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:flutter/widgets.dart' show Locale;

import '../l10n/app_localizations.dart';
import '../models/mandali.dart';
import 'hive_service.dart';
import 'identity_guard.dart';
import 'join_requests.dart';
import 'mandali_changes.dart';
import 'mandali_service.dart';
import 'mandali_cache.dart';
import 'my_mandalis.dart';
import 'notification_taps.dart';

/// Reminders for upcoming kirtan.
///
/// These are LOCAL notifications, scheduled on the device, not pushes from a
/// server. Once scheduled, Android fires them whether or not the app is
/// running, so a reminder does not depend on the phone having signal that
/// evening — which matters when half the mandali is on a hill.
///
/// Keeping them in step with Firestore is the background job's work: it
/// re-reads the sessions periodically and rewrites the schedule, so a change
/// the representative makes still reaches a phone nobody has opened.
const AndroidNotificationChannel mandaliChannel = AndroidNotificationChannel(
  'mandali_kirtan',
  'Kirtan reminders',
  description: 'Reminders for your mandali\'s upcoming kirtan.',
  importance: Importance.high,
);

/// Notification ids live in their own range so they cannot collide with the
/// daily-quote notification, which uses 1001.
const int _idBase = 20000;
const int _idSpan = 10000;

/// Change announcements get their own range again, one slot per mandali, so a
/// later change replaces the earlier banner instead of stacking.
///
/// Must sit clear of the reminder range, which is _idBase plus four slots per
/// session: 20000..60000. 40000 overlapped it once the start and next-week
/// notifications took the slot count from two to four.
const int _changeIdBase = 70000;

/// Asking to join and being added, one slot per mandali. The server's push
/// and the app's own check use the same one, so they never show twice.
const int _requestIdBase = 80000;

/// Receipts for an action the user just took. Clear of both the reminder
/// range (20000..60000) and the change range above.
const int _receiptIdBase = 90000;

class MandaliReminderService {
  MandaliReminderService._();
  static final MandaliReminderService instance = MandaliReminderService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// How far ahead to reach. Sessions beyond this are picked up by a later
  /// refresh; scheduling everything would burn alarm slots for little gain.
  static const _horizon = Duration(days: 60);

  /// Strings for a notification built in the background, where there is no
  /// BuildContext. The generated delegate loads synchronously, so the same
  /// arb files serve both the UI and the isolate rather than the Nepali
  /// being hardcoded here.
  Future<AppLocalizations> _strings() async {
    final code =
        HiveService.instance.metaBox.get('app_locale') as String? ?? 'ne';
    return AppLocalizations.delegate.load(Locale(code));
  }

  Future<void> _ensureReady() async {
    if (_ready) return;

    // zonedSchedule needs a real timezone, and "the device's timezone" is
    // the only correct answer — a mandali in Nepal must not be reminded on
    // UTC. The database is only loaded once.
    tzdata.initializeTimeZones();
    try {
      tz.setLocalLocation(
        tz.getLocation(await FlutterTimezone.getLocalTimezone()),
      );
    } catch (_) {
      // An unknown zone name should not cost the user their reminders.
      tz.setLocalLocation(tz.getLocation('Asia/Kathmandu'));
    }

    const androidInit = AndroidInitializationSettings('ic_notification');
    await _plugin.initialize(
      settings: const InitializationSettings(android: androidInit),
      onDidReceiveNotificationResponse: NotificationTaps.onTap,
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(mandaliChannel);
    _ready = true;
  }

  /// Asks for the Android 13+ notification permission. Safe to call again.
  Future<bool> requestPermission() async {
    await _ensureReady();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? true;
  }

  /// A stable id per session, so re-running the sync replaces a reminder
  /// rather than adding a second copy of it.
  static int _notificationId(String sessionId, int slot) =>
      _idBase + ((sessionId.hashCode.abs() % _idSpan) * 4) + slot;

  /// The session that follows [current] in time, for the "next week is at…"
  /// message. Sessions arrive ordered by scheduledAt.
  static MandaliSession? _nextAfter(
    List<MandaliSession> sessions,
    MandaliSession current,
  ) {
    final at = current.scheduledAt;
    if (at == null) return null;
    for (final s in sessions) {
      final t = s.scheduledAt;
      if (t != null && t.isAfter(at)) return s;
    }
    return null;
  }

  /// Rebuilds the whole schedule from Firestore.
  ///
  /// Cancels this feature's existing reminders first: a session the
  /// representative deleted or moved must not keep its old alarm, and
  /// cancelling by range is simpler to reason about than diffing.
  ///
  /// [inBackground] also tells a representative who is waiting to be added.
  /// With the app open they can see that for themselves.
  Future<int> sync({bool inBackground = false}) {
    // One at a time. Opening the app, joining and editing the programme can
    // all ask for this at once, and each run clears the alarms before
    // setting them again.
    final run = _lastSync.then((_) => _sync(inBackground));
    _lastSync = run.then<void>((_) {}, onError: (_) {});
    return run;
  }

  Future<void> _lastSync = Future<void>.value();

  Future<int> _sync(bool inBackground) async {
    await _ensureReady();

    // Sign in BEFORE reading the list. The joined-mandali list is scoped by
    // uid, and in the background isolate there is no signed-in user yet, so
    // reading it first returned nothing and quietly cancelled every
    // reminder on the device.
    //
    // A lost session reads as no mandalis for exactly that reason, so it
    // must return here rather than carry on: below, an empty list means the
    // person left every group and the alarms should go. Leaving the existing
    // reminders in place is right either way — they are already on the
    // device and still correct until somebody changes the programme.
    try {
      await MandaliService.instance.ensureSignedIn();
    } on SessionLostException catch (e) {
      debugPrint('[Reminders] sync skipped: $e');
      return 0;
    }

    // First, because it settles which mandalis there are.
    for (final p in await JoinRequests.instance.reconcile()) {
      final l10n = await _strings();
      await _showAboutRequest(p.id, p.name, l10n.mandaliAddedNotice);
    }

    final ids = MyMandalis.instance.ids;
    if (ids.isEmpty) {
      await _cancelAll();
      return 0;
    }

    // Everything that touches the network happens BEFORE the old alarms are
    // cleared. Clearing first meant an app closed, or a connection lost,
    // part way through left the phone with no reminders at all.
    final programmes = <(Mandali, List<MandaliSession>, bool)>[];
    for (final id in ids) {
      final mandali = await MandaliService.instance.fetch(id);
      if (mandali == null) continue;
      if (inBackground && mandali.isAdmin(MandaliService.instance.uid)) {
        await _tellWhoIsWaiting(mandali);
      }
      // A paused mandali is not meeting, so it gets no reminders at all.
      // Its sessions are left untouched in Firestore and start reminding
      // again by themselves once the pause expires.
      if (mandali.isSuspended) continue;
      // Straight from the server: watchSessions is cache-first, and `.first`
      // on it would reschedule reminders against the copy already on disk.
      final fetched = await MandaliService.instance.fetchSessions(id);
      programmes.add((mandali, fetched.sessions, fetched.fromCache));
    }

    await _cancelAll();

    final l10n = await _strings();
    final now = tz.TZDateTime.now(tz.local);
    final cutoff = now.add(_horizon);
    var scheduled = 0;

    for (final (mandali, stored, fromCache) in programmes) {
      // Anything the representative altered since this device last looked is
      // worth telling the user about now, not only when the kirtan nears.
      // Only against the server's own answer, though: a partial local copy
      // is missing kirtans that nobody cancelled.
      final changes = fromCache
          ? const <MandaliChange>[]
          : MandaliChanges.instance.diffAndStore(mandali.id, stored);
      if (changes.isNotEmpty) {
        await _announce(mandali, changes, l10n);
      }

      final members = MandaliCache.instance.members(mandali.id);
      final sessions = [for (final s in stored) s.namedFrom(members)];
      for (final s in sessions) {
        final at = s.scheduledAt;
        if (at == null || s.status == SessionStatus.done) continue;

        final start = tz.TZDateTime.from(at, tz.local);
        if (start.isAfter(cutoff)) continue;

        // The evening before, at 7pm — the user asked for a day's notice,
        // and a reminder that arrives at 3am is a reminder nobody reads.
        final eveBefore = tz.TZDateTime(
          tz.local,
          start.year,
          start.month,
          start.day - 1,
          19,
        );
        // And two hours ahead on the day itself.
        final sameDay = start.subtract(const Duration(hours: 2));

        scheduled += await _scheduleOne(
          id: _notificationId(s.id, 0),
          when: eveBefore,
          now: now,
          title: mandali.name,
          mandaliId: mandali.id,
          body: l10n.mandaliReminderTomorrow(s.venueLabel),
        );
        scheduled += await _scheduleOne(
          id: _notificationId(s.id, 1),
          when: sameDay,
          now: now,
          title: mandali.name,
          mandaliId: mandali.id,
          body: l10n.mandaliReminderToday(s.venueLabel),
        );

        // At the time the representative set, say it has started — nobody
        // has to remember to tap anything for this to happen.
        scheduled += await _scheduleOne(
          id: _notificationId(s.id, 2),
          when: start,
          now: now,
          title: mandali.name,
          mandaliId: mandali.id,
          body: l10n.mandaliStartedNow(s.venueLabel),
        );

        // And when it is over, say whose house is next, which is the thing
        // everyone asks on the way out.
        final ends = s.endsAt;
        if (ends != null) {
          final next = _nextAfter(sessions, s);
          scheduled += await _scheduleOne(
            id: _notificationId(s.id, 3),
            when: tz.TZDateTime.from(ends, tz.local),
            now: now,
            title: mandali.name,
            mandaliId: mandali.id,
            body: next == null
                ? l10n.mandaliEndedNoNext
                : l10n.mandaliNextAt(next.venueLabel),
          );
        }
      }
    }
    return scheduled;
  }

  Future<void> _tellWhoIsWaiting(Mandali mandali) async {
    try {
      final waiting = await MandaliService.instance.fetchRequests(mandali.id);
      final fresh = await JoinRequests.instance.markSeen(mandali.id, [
        for (final r in waiting) r.uid,
      ]);
      if (fresh == 0) return;
      final l10n = await _strings();
      await _showAboutRequest(
        mandali.id,
        mandali.name,
        _askingText(l10n, waiting.last.name, waiting.length),
      );
    } catch (e) {
      debugPrint('Requests to join not checked: $e');
    }
  }

  static String _askingText(AppLocalizations l10n, String name, int count) =>
      count > 1
      ? l10n.mandaliRequestNoticeMany('$count')
      : l10n.mandaliRequestNotice(name);

  /// Shows what the server pushed about a request to join.
  ///
  /// Runs in Firebase's background isolate too, so it must not touch Hive:
  /// the app may have it open. The language therefore comes in the message.
  Future<void> showPush(Map<String, dynamic> data) async {
    final id = data['mandali_id'], title = data['mandali'];
    if (id is! String || title is! String) return;
    final l10n = await AppLocalizations.delegate.load(
      Locale(data['lang'] == 'en' ? 'en' : 'ne'),
    );
    final body = switch (data['type']) {
      'mandali_request' => _askingText(
        l10n,
        '${data['name'] ?? ''}',
        int.tryParse('${data['count']}') ?? 1,
      ),
      'mandali_added' => l10n.mandaliAddedNotice,
      _ => null,
    };
    if (body == null) return;
    await _ensureReady();
    await _showAboutRequest(id, title, body);
  }

  Future<void> _showAboutRequest(String id, String title, String body) async {
    try {
      await _plugin.show(
        id: _requestIdBase + (id.hashCode.abs() % _idSpan),
        title: title,
        body: body,
        payload: NotificationTaps.mandali(id),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            mandaliChannel.id,
            mandaliChannel.name,
            channelDescription: mandaliChannel.description,
            importance: Importance.high,
            priority: Priority.high,
            styleInformation: BigTextStyleInformation(
              body,
              contentTitle: title,
            ),
          ),
        ),
      );
    } catch (e) {
      debugPrint('Request notice not shown: $e');
    }
  }

  /// Shows one notification summarising what the representative changed.
  ///
  /// One per mandali, not one per change: three edits in a row should read as
  /// "3 changes", not fill the shade.
  Future<void> _announce(
    Mandali mandali,
    List<MandaliChange> changes,
    AppLocalizations l10n,
  ) async {
    final body = changes.length == 1
        ? switch (changes.first.kind) {
            MandaliChangeKind.added => l10n.mandaliChangeNew(
              changes.first.venue,
            ),
            MandaliChangeKind.moved => l10n.mandaliChangeMoved(
              changes.first.venue,
            ),
            MandaliChangeKind.toMandir => l10n.mandaliChangeMandir,
            MandaliChangeKind.cancelled => l10n.mandaliChangeCancelled,
            MandaliChangeKind.started => l10n.mandaliChangeStarted(
              changes.first.venue,
            ),
          }
        : l10n.mandaliChangeMany(changes.length);

    try {
      await _plugin.show(
        id: _changeIdBase + (mandali.id.hashCode.abs() % _idSpan),
        title: mandali.name,
        body: body,
        payload: NotificationTaps.mandali(mandali.id),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            mandaliChannel.id,
            mandaliChannel.name,
            channelDescription: mandaliChannel.description,
            importance: Importance.high,
            priority: Priority.high,
            styleInformation: BigTextStyleInformation(
              body,
              contentTitle: mandali.name,
            ),
          ),
        ),
      );
    } catch (e) {
      debugPrint('Mandali change notice not shown: $e');
    }
  }

  Future<int> _scheduleOne({
    required int id,
    required tz.TZDateTime when,
    required tz.TZDateTime now,
    required String title,
    required String body,
    required String mandaliId,
  }) async {
    // A reminder for a moment that has passed would fire immediately.
    if (!when.isAfter(now)) return 0;
    try {
      await _plugin.zonedSchedule(
        id: id,
        scheduledDate: when,
        title: title,
        body: body,
        payload: NotificationTaps.mandali(mandaliId),
        // inexactAllowWhileIdle deliberately, not an exact alarm: Android 13+
        // gates exact alarms behind SCHEDULE_EXACT_ALARM, which Play restricts
        // to alarm-clock-like apps. A kirtan reminder is fine a few minutes
        // either side, and this needs no permission and no prompt.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            mandaliChannel.id,
            mandaliChannel.name,
            channelDescription: mandaliChannel.description,
            importance: Importance.high,
            priority: Priority.high,
            styleInformation: BigTextStyleInformation(
              body,
              contentTitle: title,
            ),
          ),
        ),
      );
      return 1;
    } catch (e) {
      debugPrint('Mandali reminder not scheduled: $e');
      return 0;
    }
  }

  /// Shows one notification immediately.
  ///
  /// Used as a receipt for things the user just did — saying they are
  /// coming to a kirtan, for one. A local notification costs nothing and
  /// needs no server, and unlike a snackbar it is still there in the shade
  /// an hour later when they want to check what they actually answered.
  ///
  /// Keyed per id so repeating the same action replaces the banner rather
  /// than stacking a new one each time.
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required String mandaliId,
  }) async {
    await _ensureReady();
    try {
      await _plugin.show(
        id: _receiptIdBase + (id.abs() % _idSpan),
        title: title,
        body: body,
        payload: NotificationTaps.mandali(mandaliId),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            mandaliChannel.id,
            mandaliChannel.name,
            channelDescription: mandaliChannel.description,
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            styleInformation: BigTextStyleInformation(
              body,
              contentTitle: title,
            ),
          ),
        ),
      );
    } catch (e) {
      debugPrint('Mandali receipt not shown: $e');
    }
  }

  /// Takes back what [showNow] showed under the same [id].
  Future<void> dismiss(int id) async {
    await _ensureReady();
    await _plugin.cancel(id: _receiptIdBase + (id.abs() % _idSpan));
  }

  /// Drops every reminder this feature scheduled, without touching auth.
  ///
  /// Used on sign-out. Going through [sync] there would call
  /// ensureSignedIn and hand the device a brand new anonymous account as a
  /// side effect of signing out.
  Future<void> cancelAllReminders() async {
    await _ensureReady();
    await _cancelAll();
  }

  Future<void> _cancelAll() async {
    final pending = await _plugin.pendingNotificationRequests();
    for (final p in pending) {
      if (p.id >= _idBase && p.id < _idBase + _idSpan * 4) {
        await _plugin.cancel(id: p.id);
      }
    }
  }
}
