import 'dart:ui' show PlatformDispatcher;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'core/theme/app_theme.dart';
import 'core/router/app_router.dart';
import 'core/config/firebase_options.dart';

class _ErrorScreen extends StatelessWidget {
  final String message;
  final StackTrace? stackTrace;
  const _ErrorScreen({required this.message, this.stackTrace});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Conect',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, color: Colors.redAccent, size: 64),
                const SizedBox(height: 16),
                const Text(
                  'Something went wrong',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: Colors.grey),
                ),
                if (stackTrace != null) ...[
                  const SizedBox(height: 12),
                  SelectableText(
                    stackTrace.toString(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 10, fontFamily: 'monospace'),
                    maxLines: 6,
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () {
                    runApp(const ProviderScope(child: ConectApp()));
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
<<<<<<< HEAD
  // Firebase is configured for web only in this project. Do not let a missing
  // platform configuration prevent the Flutter app (and its splash/login
  // routes) from starting on Android or iOS.
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    await FirebaseAnalytics.instance.logAppOpen();
  } catch (error, stackTrace) {
    debugPrint('Firebase startup skipped: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
=======

  ErrorWidget.builder = (FlutterErrorDetails details) {
    return _ErrorScreen(
      message: details.exception.toString(),
      stackTrace: details.stack,
    );
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    debugPrint('[UncaughtError] $error\n$stack');
    return true;
  };

  await _initialize();

>>>>>>> 6a594c3c4bb7971e8a83334fa722e9a18ef8c5d5
  runApp(const ProviderScope(child: ConectApp()));
}

Future<void> _initialize() async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    try {
      await FirebaseAnalytics.instance.logAppOpen();
    } catch (e) {
      debugPrint('[FirebaseAnalytics] $e');
    }
  } catch (e, s) {
    debugPrint('[Firebase init skipped, continuing without Firebase] $e\n$s');
  }
}

class ConectApp extends ConsumerWidget {
  const ConectApp({super.key, this.onChangeInstitution});

  final VoidCallback? onChangeInstitution;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider(onChangeInstitution));
    return MaterialApp.router(
      title: 'Conect',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: router,
    );
  }
}
