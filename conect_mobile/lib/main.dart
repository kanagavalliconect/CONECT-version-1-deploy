import 'dart:async';

import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:flutter/services.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'core/theme/app_theme.dart';
import 'core/router/app_router.dart';
import 'firebase_options.dart';
import 'core/theme/theme_provider.dart';
import 'features/auth/presentation/providers/auth_provider.dart';
import 'features/notifications/data/services/push_notification_service.dart';
import 'features/notifications/presentation/providers/notification_provider.dart';

final _scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

const _localPushChannel = MethodChannel('com.conect.notifications/local');

void _handlePushMessage(
  WidgetRef ref,
  RemoteMessage message, {
  bool showSystemNotification = false,
  bool opened = false,
}) {
  ref.invalidate(notificationsProvider);
  ref.invalidate(unreadNotificationCountProvider);

  if (opened) {
    final data = message.data;
    final entityId = data['entityId']?.toString();
    final destination = switch (data['entityType']?.toString().toUpperCase()) {
      'CHAT' when entityId != null && entityId.isNotEmpty =>
        '/chat/${Uri.encodeComponent(entityId)}',
      'SOCIAL_CHAT' when entityId != null && entityId.isNotEmpty =>
        '/social-chat/${Uri.encodeComponent(entityId)}',
      'ANNOUNCEMENT' => '/announcements',
      'FEED_ANNOUNCEMENT' => '/feeds',
      'HOMEWORK' => switch (ref.read(authProvider).user?.role.toUpperCase()) {
          'PARENT' || 'STUDENT' => '/homework',
          'TEACHER' => '/teacher/homework',
          'ADMIN' => '/admin/homework',
          _ => null,
        },
      _ => null,
    };
    if (destination != null) ref.read(routerProvider).go(destination);
  }

  if (showSystemNotification) {
    final title = message.notification?.title ??
        message.data['title']?.toString() ??
        'New notification';
    final body = message.notification?.body ??
        message.data['body']?.toString() ??
        'Open Conect to see what is new.';
    unawaited(
      _localPushChannel.invokeMethod<void>('show', {
        'id': message.messageId?.hashCode ??
            DateTime.now().millisecondsSinceEpoch,
        'title': title,
        'body': body,
      }).catchError((Object error) {
        debugPrint('Could not show foreground notification: $error');
      }),
    );
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiveKitClient.initialize();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await FirebaseAnalytics.instance.logAppOpen();
  runApp(const ProviderScope(child: ConectApp()));
}

class ConectApp extends ConsumerWidget {
  const ConectApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeState = ref.watch(themeProvider);
    final authState = ref.watch(authProvider);

    ref.listen<AuthState>(authProvider, (previous, next) {
      final user = next.user;
      if (user == null || user.id == previous?.user?.id) return;
      unawaited(
        PushNotificationService.instance.start(
          user.id,
          onMessage: (message) => _handlePushMessage(
            ref,
            message,
            showSystemNotification: true,
          ),
          onOpened: (message) => _handlePushMessage(
            ref,
            message,
            opened: true,
          ),
        ),
      );
    });

    // Block rendering until we know whether a session exists.
    // This prevents a flash of the default theme before the real theme loads.
    final needsSessionCheck = authState.isBootstrapping;

    return MaterialApp.router(
      title: 'Conect',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.fromState(themeState), // ← dynamic
      routerConfig: router,
      scaffoldMessengerKey: _scaffoldMessengerKey,
      builder: (context, child) {
        if (needsSessionCheck) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return child ?? const SizedBox.shrink();
      },
    );
  }
}
