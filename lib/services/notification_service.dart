import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'hive_service.dart';
import 'mandali_reminder_service.dart';
import 'notification_taps.dart';

/// All installs subscribe to this topic; the daily Cloud Function publishes
/// one Gita quote a day to it rather than tracking per-device tokens.
const String dailyQuoteTopic = 'daily_gita_quote';

/// A fixed id so today's notification replaces yesterday's rather than
/// stacking a new one every day.
const int _dailyQuoteNotificationId = 1001;

const AndroidNotificationChannel _dailyQuoteChannel = AndroidNotificationChannel(
  'daily_gita_quote',
  'Daily Gita Quote',
  description: 'One Shrimad Bhagavad Gita verse a day, with its Nepali meaning.',
  importance: Importance.high,
);

/// Messages the team writes in the admin panel and sends to every phone. A
/// channel of its own, so somebody can turn these off in the phone's settings
/// and keep the daily verse, or the other way round.
///
/// The id is also in AndroidManifest.xml and in the panel (bhajanPush.ts).
const AndroidNotificationChannel announcementsChannel =
    AndroidNotificationChannel(
      'announcements',
      'सूचना · Announcements',
      description: 'News from Bhajan Sangraha, such as new bhajans.',
      importance: Importance.high,
    );

/// Clear of the daily verse (1001) and the mandali ranges (20000 and up).
const int _announcementIdBase = 2000;

final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();

bool _localNotificationsReady = false;

/// The Cloud Function sends a data-only FCM message (see
/// functions/index.js) rather than a `notification` payload, so Android
/// never auto-renders it with its own basic (single-line, no line-break)
/// notification — this is what actually builds and shows it, using
/// BigTextStyle so the blank line between the shlok and its Nepali meaning
/// survives on screen instead of being flattened.
Future<void> _ensureLocalNotificationsReady() async {
  if (_localNotificationsReady) return;
  const androidInit = AndroidInitializationSettings('ic_notification');
  await _localNotifications.initialize(
    settings: const InitializationSettings(android: androidInit),
    onDidReceiveNotificationResponse: NotificationTaps.onTap,
  );
  final android = _localNotifications
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  await android?.createNotificationChannel(_dailyQuoteChannel);
  await android?.createNotificationChannel(announcementsChannel);
  _localNotificationsReady = true;
}

Future<void> _showQuoteNotification(RemoteMessage message) async {
  final title = message.data['title'];
  final body = message.data['body'];
  if (title == null || body == null) return;
  await showDailyVerse(
    title: title,
    body: body,
    quoteId: message.data['quote_id'],
  );
}

@visibleForTesting
Future<void> showDailyVerse({
  required String title,
  required String body,
  String? quoteId,
}) async {
  await _ensureLocalNotificationsReady();
  await _localNotifications.show(
    id: _dailyQuoteNotificationId,
    title: title,
    body: body,
    payload: quoteId == null ? null : NotificationTaps.gita(quoteId),
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        _dailyQuoteChannel.id,
        _dailyQuoteChannel.name,
        channelDescription: _dailyQuoteChannel.description,
        importance: Importance.high,
        priority: Priority.high,
        styleInformation: BigTextStyleInformation(body, contentTitle: title),
      ),
    ),
  );
}

/// Android draws an announcement itself while the app is closed or behind
/// another one. With the app open it draws nothing, so this does.
@visibleForTesting
Future<void> showAnnouncement(RemoteMessage message) async {
  final title = message.notification?.title;
  final body = message.notification?.body;
  if (title == null || body == null) return;
  await _ensureLocalNotificationsReady();
  await _localNotifications.show(
    id: _announcementIdBase + ((message.messageId ?? body).hashCode.abs() % 10000),
    title: title,
    body: body,
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        announcementsChannel.id,
        announcementsChannel.name,
        channelDescription: announcementsChannel.description,
        importance: Importance.high,
        priority: Priority.high,
        styleInformation: BigTextStyleInformation(body, contentTitle: title),
      ),
    ),
  );
}

@visibleForTesting
bool isAnnouncement(RemoteMessage message) =>
    message.data['type'] == 'admin_broadcast';

/// Runs in a separate isolate when a data message arrives while the app is
/// backgrounded or fully killed — must stay a top-level function per
/// firebase_messaging's requirements, and cannot touch any app/UI state
/// beyond what it sets up for itself here.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (isAnnouncement(message)) return; // Android has already drawn it.
  if (_isAboutMandali(message)) {
    await MandaliReminderService.instance.showPush(message.data);
  } else {
    await _showQuoteNotification(message);
  }
}

/// Somebody asking to join, or having been added: see functions/index.js.
bool _isAboutMandali(RemoteMessage message) =>
    '${message.data['type']}'.startsWith('mandali_');

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  Future<void> init() async {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    try {
      await _ensureLocalNotificationsReady();
      await NotificationTaps.readLaunch(_localNotifications);
    } catch (e) {
      // Subscribing below still works, and is what brings tomorrow's verse.
      debugPrint('Local notifications not ready: $e');
    }
    FirebaseMessaging.onMessage.listen((message) {
      if (_isAboutMandali(message)) {
        // Being added is something this phone has to act on, and doing so
        // shows the notice. Anything else is only shown.
        unawaited(
          message.data['type'] == 'mandali_added'
              ? MandaliReminderService.instance.sync()
              : MandaliReminderService.instance.showPush(message.data),
        );
        return;
      }
      if (isAnnouncement(message)) {
        unawaited(showAnnouncement(message));
        return;
      }
      if (dailyVerseOn) unawaited(_showQuoteNotification(message));
    });

    try {
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      await _applyDailyVerse();
    } catch (e) {
      debugPrint('Notification setup failed: $e');
    }
  }

  static const _dailyVerseKey = 'daily_verse_on';

  bool get dailyVerseOn =>
      HiveService.instance.metaBox.get(_dailyVerseKey, defaultValue: true)
          as bool;

  /// Turns the daily verse on or off. The choice is on the phone at once;
  /// telling the server waits for a connection, and [init] says it again at
  /// every start in case it never got through.
  ///
  /// False when it is on but the phone itself blocks this app's notifications.
  Future<bool> setDailyVerse(bool on) async {
    await HiveService.instance.metaBox.put(_dailyVerseKey, on);
    unawaited(
      _applyDailyVerse().catchError((Object e) {
        debugPrint('Daily verse choice not sent yet: $e');
      }),
    );
    if (!on) return true;
    try {
      final settings = await FirebaseMessaging.instance.requestPermission();
      return settings.authorizationStatus != AuthorizationStatus.denied;
    } catch (e) {
      debugPrint('Notification permission not read: $e');
      return true;
    }
  }

  Future<void> _applyDailyVerse() => dailyVerseOn
      ? FirebaseMessaging.instance.subscribeToTopic(dailyQuoteTopic)
      : FirebaseMessaging.instance.unsubscribeFromTopic(dailyQuoteTopic);
}
