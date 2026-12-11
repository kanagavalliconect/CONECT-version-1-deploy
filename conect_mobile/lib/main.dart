import 'dart:async';

import 'package:flutter/material.dart';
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

void _handlePushMessage(WidgetRef ref, RemoteMessage message) {
  ref.invalidate(notificationsProvider);
  ref.invalidate(unreadNotificationCountProvider);
  final notification = message.notification;
  final text = [notification?.title, notification?.body]
      .whereType<String>()
      .where((value) => value.isNotEmpty)
      .join(' · ');
  if (text.isNotEmpty) {
    _scaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
    );
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
          onMessage: (message) => _handlePushMessage(ref, message),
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
