import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class DownloadNotificationService {
  DownloadNotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static Future<bool?>? _initialization;

  static Future<void> showComplete(String fileName) async {
    if (kIsWeb || !Platform.isAndroid) return;

    try {
      _initialization ??= _plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_notification'),
        ),
      );
      await _initialization;
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();

      await _plugin.show(
        DateTime.now().millisecondsSinceEpoch % 0x7ffffffe + 1,
        'Download complete',
        '$fileName was saved to your selected folder.',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'post_downloads',
            'Post downloads',
            channelDescription: 'Notifications when feed posts are downloaded',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            icon: 'ic_stat_notification',
          ),
        ),
      );
    } catch (error) {
      debugPrint('Could not show post download notification: $error');
    }
  }
}
