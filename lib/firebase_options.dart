// Firebase config for project "vetapp-bharat".
//
// Web is configured from the app registered in the Firebase console. Android
// and iOS have NOT been registered yet — register them in the console (or run
// `flutterfire configure --project=vetapp-bharat`) and fill in their blocks
// before building for mobile. They throw a clear error until then rather than
// silently connecting with the wrong app id.
//
// These values are not secrets: every Firebase client ships them. Access is
// controlled by firestore.rules / storage.rules, not by hiding this file.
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
    apiKey: 'AIzaSyBtcrp3TaQaaFB2a-T3Na9sClP3NmK-xsc',
    appId: '1:592813931244:web:f445ca320f9e5e88e903c9',
    messagingSenderId: '592813931244',
    projectId: 'vetapp-bharat',
    authDomain: 'vetapp-bharat.firebaseapp.com',
    storageBucket: 'vetapp-bharat.firebasestorage.app',
    measurementId: 'G-TGMN3HGRWH',
  );

  static FirebaseOptions get android => throw UnsupportedError(
        'Android is not registered in the vetapp-bharat Firebase project yet. '
        'Add an Android app (package com.soumyagupta.petapp) in the Firebase '
        'console, then run `flutterfire configure --project=vetapp-bharat`.',
      );

  static FirebaseOptions get ios => throw UnsupportedError(
        'iOS is not registered in the vetapp-bharat Firebase project yet. '
        'Add an iOS app (bundle id com.soumyagupta.petapp) in the Firebase '
        'console, then run `flutterfire configure --project=vetapp-bharat`.',
      );
}
