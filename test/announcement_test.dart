import 'package:bhajan_sangraha/services/notification_service.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('only a message from the panel counts as an announcement', () {
    expect(
      isAnnouncement(const RemoteMessage(data: {'type': 'admin_broadcast'})),
      isTrue,
    );
    expect(
      isAnnouncement(const RemoteMessage(data: {'type': 'mandali_added'})),
      isFalse,
    );
    // The daily verse carries no type at all.
    expect(
      isAnnouncement(const RemoteMessage(data: {'title': 'a', 'body': 'b'})),
      isFalse,
    );
  });

  test('the channel id is the one the panel sends to', () {
    expect(announcementsChannel.id, 'announcements');
    expect(announcementsChannel.importance.value, 4);
  });

  test('the background handler leaves announcements to Android', () async {
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dexterous.com/flutter/local_notifications'),
          (call) async {
            calls.add(call.method);
            return null;
          },
        );
    await firebaseMessagingBackgroundHandler(
      const RemoteMessage(
        data: {'type': 'admin_broadcast'},
        notification: RemoteNotification(title: 'a', body: 'b'),
      ),
    );
    expect(calls, isEmpty);
  });
}
