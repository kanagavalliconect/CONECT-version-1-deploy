import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    throw UnsupportedError(
      'DefaultFirebaseOptions have not been configured for this platform.',
    );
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
}