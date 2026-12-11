import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    throw UnsupportedError(
      'DefaultFirebaseOptions have not been configured for this platform.',
    );
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBsrUae8OfPHn7ruNIP3Ylm5WsPv_P0kso',
    appId: '1:676856714935:web:b19bfe32462a6022ae5f32',
    messagingSenderId: '676856714935',
    projectId: 'conect-app-9943e',
    authDomain: 'conect-app-9943e.firebaseapp.com',
    storageBucket: 'conect-app-9943e.firebasestorage.app',
    measurementId: 'G-NBKK7PNRWX',
  );
}
