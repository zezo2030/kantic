import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../../core/services/firebase_service.dart';
import '../../../main.dart';
import 'notification_router.dart';

/// Routes push notification taps and keeps the in-app list fresh.
///
/// Showing the foreground notification belongs to [FirebaseService] alone:
/// this class used to show a second copy of every push on another channel
/// and to re-initialize the shared local-notifications plugin, which replaced
/// FirebaseService's tap handler.
class FirebaseMessagingService {
  FirebaseMessagingService();

  /// Set by the app once its NotificationsCubit exists (see main.dart).
  static VoidCallback? onForegroundMessage;

  Future<void> initialize() async {
    final messaging = FirebaseMessaging.instance;

    FirebaseMessaging.onMessage.listen((_) => onForegroundMessage?.call());

    // Tapped while the app was in the background.
    FirebaseMessaging.onMessageOpenedApp.listen(
      (message) => _openWhenReady(message.data),
    );

    // Tapped a local notification FirebaseService showed in the foreground.
    FirebaseService.onNotificationTap = _openWhenReady;

    // Launched from a terminated state by a tap. This runs before runApp, so
    // wait for the navigator instead of dropping the tap.
    final initialMessage = await messaging.getInitialMessage();
    if (initialMessage != null) {
      _openWhenReady(initialMessage.data);
    }
  }

  void _openWhenReady(Map<String, dynamic> data, [int attempt = 0]) {
    final navigator = navigatorKey.currentState;
    if (navigator == null) {
      if (attempt < 30) {
        Timer(
          const Duration(milliseconds: 300),
          () => _openWhenReady(data, attempt + 1),
        );
      }
      return;
    }
    openNotificationTarget(navigator, data['type']?.toString(), data);
  }
}
