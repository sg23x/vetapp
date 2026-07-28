// DEMO / EMULATOR values — NOT a real Firebase project.
//
// These are syntactically valid so Firebase.initializeApp() succeeds and the
// app runs against the local Firebase Emulator Suite (project "demo-petapp",
// run with --dart-define=USE_EMULATOR=true).
//
// For a REAL backend, overwrite this file:
//     flutterfire configure --project=<your-project-id>
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'This platform is not configured. Run `flutterfire configure`.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAIEZ-0BOfLJoVUaEbUaJoxnQN-tbgNj5c',
    appId: '1:377101570478:web:bc6bf44862bbac0f97783f',
    messagingSenderId: '377101570478',
    projectId: 'vetapp-21c6d',
    authDomain: 'vetapp-21c6d.firebaseapp.com',
    storageBucket: 'vetapp-21c6d.firebasestorage.app',
    measurementId: 'G-TNNYEK2H46',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCaej-ArlJwqanQZP2Tvd57lAJAg4ywzJo',
    appId: '1:377101570478:android:1e0f1d9ae44bf31d97783f',
    messagingSenderId: '377101570478',
    projectId: 'vetapp-21c6d',
    storageBucket: 'vetapp-21c6d.firebasestorage.app',
  );
  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyAdP3dIYeiWzI8wb7MFfVI1qaGWg6-dSLc',
    appId: '1:377101570478:ios:889feeccd92d319b97783f',
    messagingSenderId: '377101570478',
    projectId: 'vetapp-21c6d',
    storageBucket: 'vetapp-21c6d.firebasestorage.app',
    iosBundleId: 'com.soumyagupta.petapp',
  );
}
