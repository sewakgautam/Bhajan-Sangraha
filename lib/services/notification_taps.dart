import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// What a tapped notification should open.
///
/// The app has two notification services sharing one plugin, and the plugin
/// keeps a single tap callback, so both register [onTap] and the payload says
/// what was tapped. It waits in [pending] until there is a screen to open it
/// from: a tap can be what started the app.
class NotificationTaps {
  NotificationTaps._();

  static final pending = ValueNotifier<String?>(null);

  static const _gita = 'gita:';
  static const _mandali = 'mandali:';

  static String gita(String quoteId) => '$_gita$quoteId';
  static String mandali(String mandaliId) => '$_mandali$mandaliId';

  static String? gitaIdOf(String payload) => _after(_gita, payload);
  static String? mandaliIdOf(String payload) => _after(_mandali, payload);

  static String? _after(String prefix, String payload) =>
      payload.startsWith(prefix) && payload.length > prefix.length
      ? payload.substring(prefix.length)
      : null;

  static void onTap(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    pending.value = payload;
  }

  /// The tap that started the app, which the callback never hears about.
  static Future<void> readLaunch(FlutterLocalNotificationsPlugin plugin) async {
    try {
      final launch = await plugin.getNotificationAppLaunchDetails();
      final response = launch?.notificationResponse;
      if (launch?.didNotificationLaunchApp == true && response != null) {
        onTap(response);
      }
    } catch (e) {
      debugPrint('Launch notification not read: $e');
    }
  }
}
