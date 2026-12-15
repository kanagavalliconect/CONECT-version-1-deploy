import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/network/dio_client.dart';

class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();
  static const _webVapidKey = String.fromEnvironment('FIREBASE_WEB_VAPID_KEY');

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  StreamSubscription<String>? _tokenSubscription;
  StreamSubscription<RemoteMessage>? _messageSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;
  String? _userId;
  bool _starting = false;

  Future<void> start(
    String userId, {
    required void Function(RemoteMessage) onMessage,
    required void Function(RemoteMessage) onOpened,
  }) async {
    if (_userId == userId || _starting) return;
    _starting = true;
    try {
      if (_userId != null) await unregister();

      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        debugPrint('Push notifications are disabled for this app.');
        return;
      }
      _userId = userId;

      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      if (kIsWeb && _webVapidKey.isEmpty) {
        debugPrint('Set FIREBASE_WEB_VAPID_KEY to enable browser push alerts.');
        return;
      }

      final token = await _messaging.getToken(
        vapidKey: kIsWeb ? _webVapidKey : null,
      );
      if (token != null && token.isNotEmpty) {
        await _registerToken(token);
      }

      _tokenSubscription = _messaging.onTokenRefresh.listen((token) {
        unawaited(_registerToken(token));
      });
      _messageSubscription = FirebaseMessaging.onMessage.listen(onMessage);
      _openedSubscription =
          FirebaseMessaging.onMessageOpenedApp.listen(onOpened);
      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) onOpened(initialMessage);
    } catch (error) {
      debugPrint('Push notification setup failed: $error');
    } finally {
      _starting = false;
    }
  }

  Future<void> _registerToken(String token) async {
    try {
      await DioClient.instance.client.post(
        '/notifications/device-token',
        data: {
          'token': token,
          'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
        },
      );
    } catch (error) {
      debugPrint('Could not register push token: $error');
    }
  }

  Future<void> unregister() async {
    final userId = _userId;
    try {
      if (userId != null) {
        final token = await _messaging.getToken(
          vapidKey: kIsWeb && _webVapidKey.isNotEmpty ? _webVapidKey : null,
        );
        if (token != null && token.isNotEmpty) {
          await DioClient.instance.client.delete(
            '/notifications/device-token',
            data: {'token': token},
          );
        }
      }
    } catch (error) {
      debugPrint('Could not remove push token during logout: $error');
    } finally {
      await _tokenSubscription?.cancel();
      await _messageSubscription?.cancel();
      await _openedSubscription?.cancel();
      _tokenSubscription = null;
      _messageSubscription = null;
      _openedSubscription = null;
      _userId = null;
    }
  }
}
