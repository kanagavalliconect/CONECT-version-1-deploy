import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'core/theme/app_theme.dart';
import 'core/router/app_router.dart';
import 'core/config/firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
  runApp(const ProviderScope(child: ConectApp()));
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

