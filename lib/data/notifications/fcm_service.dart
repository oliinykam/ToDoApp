import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'notification_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Background FCM notification received
}

/// Manages Firebase Cloud Messaging (FCM) push notifications and device tokens.
class FcmService {
  final FirebaseMessaging? _messaging;
  final FirebaseFirestore? _firestore;
  final NotificationService _notificationService;

  FcmService({
    FirebaseMessaging? messaging,
    FirebaseFirestore? firestore,
    required NotificationService notificationService,
  })  : _messaging = messaging,
        _firestore = firestore,
        _notificationService = notificationService;

  Future<void> initialise({String? userId}) async {
    final messaging = _getMessaging();
    if (messaging == null) return;

    try {
      // 1. Request permissions (especially Android 13+ POST_NOTIFICATIONS & iOS APNs)
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional) {
        // 2. Fetch and persist FCM Token
        final token = await messaging.getToken();
        if (token != null && userId != null) {
          await _saveTokenToFirestore(userId, token);
        }

        // 3. Listen to token refreshes
        messaging.onTokenRefresh.listen((newToken) {
          if (userId != null) {
            _saveTokenToFirestore(userId, newToken);
          }
        });

        // 4. Foreground notification handling -> show local notification
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          final notification = message.notification;
          if (notification != null) {
            _notificationService.scheduleReminder(
              reminderId: message.messageId ?? DateTime.now().toIso8601String(),
              taskId: message.data['taskId'] ?? '',
              taskTitle: notification.title ?? 'Оновлення завдання',
              scheduledAt: DateTime.now().add(const Duration(seconds: 1)),
            );
          }
        });

        // 5. Background message handler
        FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      }
    } catch (_) {
      // Graceful fallback for environments without Google Play Services
    }
  }

  Future<void> _saveTokenToFirestore(String userId, String token) async {
    final firestore = _getFirestore();
    if (firestore == null) return;

    try {
      await firestore.collection('users').doc(userId).set({
        'fcm_token': token,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  FirebaseMessaging? _getMessaging() {
    if (_messaging != null) return _messaging;
    try {
      return FirebaseMessaging.instance;
    } catch (_) {
      return null;
    }
  }

  FirebaseFirestore? _getFirestore() {
    if (_firestore != null) return _firestore;
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }
}
