import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    if (defaultTargetPlatform == TargetPlatform.android) return android;
    return web;
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAOGvkOzrJzYa8FxhAFjLRssy7K8izEz-U',
    appId: '1:889485700155:web:366382f9f1b7260d22001e',
    messagingSenderId: '889485700155',
    projectId: 'conect-baf32',
    authDomain: 'conect-baf32.firebaseapp.com',
    storageBucket: 'conect-baf32.firebasestorage.app',
    measurementId: 'G-6F6MT9CTHM',
  );

  /// Android fallback for the same Firebase project. The app's core API traffic
  /// goes to Railway, so Firebase is non-critical; if these values cannot reach
  /// Firebase on Android, main.dart catches the error and the app still starts.
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAOGvkOzrJzYa8FxhAFjLRssy7K8izEz-U',
    appId: '1:889485700155:android:366382f9f1b7260d22001e',
    messagingSenderId: '889485700155',
    projectId: 'conect-baf32',
    storageBucket: 'conect-baf32.firebasestorage.app',
  );
}