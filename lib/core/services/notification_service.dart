import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Background message handler must be a top-level function.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // No-op for v1: taps are handled via onMessageOpenedApp / getInitialMessage.
}

/// FCM integration for reminder push notifications (spec 7.1).
class NotificationService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  /// Requests permission and returns the device FCM token (null on failure or
  /// where unsupported). Web push needs a service worker
  /// (web/firebase-messaging-sw.js) and a VAPID key; until those are set up we
  /// skip it entirely so the browser never shows a permission prompt that leads
  /// nowhere.
  Future<String?> requestAndGetToken({String? vapidKey}) async {
    if (kIsWeb && vapidKey == null) return null;
    try {
      await _messaging.requestPermission(alert: true, badge: true, sound: true);
      return await _messaging.getToken(vapidKey: vapidKey);
    } catch (e) {
      debugPrint('FCM token error: $e');
      return null;
    }
  }

  Stream<String> get onTokenRefresh => _messaging.onTokenRefresh;

  /// Wires up "notification tapped" deep-linking. [onOpened] receives the
  /// message data (expects a `petId` to route to that pet's Health Record).
  Future<void> initTapHandling(
    void Function(RemoteMessage message) onOpened,
  ) async {
    FirebaseMessaging.onMessageOpenedApp.listen(onOpened);
    final initial = await _messaging.getInitialMessage();
    if (initial != null) onOpened(initial);
  }

  Stream<RemoteMessage> get onForegroundMessage =>
      FirebaseMessaging.onMessage;
}
