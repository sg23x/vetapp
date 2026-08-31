import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'app.dart';
import 'core/services/notification_service.dart';
import 'firebase_options.dart';

/// Run against local Firebase emulators with:
///   flutter run --dart-define=USE_EMULATOR=true
const bool useEmulator =
    bool.fromEnvironment('USE_EMULATOR', defaultValue: false);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Clean web URLs (/id/<shareId>) instead of hash URLs, so share links and QR
  // codes resolve to the SPA routes. No-op on mobile.
  usePathUrlStrategy();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Crash reporting. Crashlytics has no web implementation, so this is mobile
  // only — on web the app runs exactly as before and reports nothing. Debug
  // builds are excluded so local crashes don't pollute the production crash
  // rate the Phase 6 gate measures.
  if (!kIsWeb) {
    await FirebaseCrashlytics.instance
        .setCrashlyticsCollectionEnabled(kReleaseMode);
    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      FirebaseCrashlytics.instance.recordFlutterFatalError(details);
    };
    // Errors raised outside the Flutter framework (async gaps, platform code).
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
  }

  if (useEmulator) {
    // On a physical device, localhost is the phone itself — pass the Mac's LAN IP
    // via --dart-define=EMULATOR_HOST=192.168.x.x so the phone reaches the emulators.
    const overrideHost = String.fromEnvironment('EMULATOR_HOST');
    final host = overrideHost.isNotEmpty
        ? overrideHost
        : (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
            ? '10.0.2.2'
            : 'localhost';
    try {
      await FirebaseAuth.instance.useAuthEmulator(host, 9099);
      // Phone OTP on a simulator/emulator has no APNs push and no reCAPTCHA.
      // Disabling app verification routes verifyPhoneNumber straight through the
      // Auth emulator, which issues the code directly (otherwise the iOS SDK
      // crashes fetching reCAPTCHA config — PhoneAuthProvider.swift).
      await FirebaseAuth.instance.setSettings(
        appVerificationDisabledForTesting: true,
      );
      FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
      await FirebaseStorage.instance.useStorageEmulator(host, 9199);
      FirebaseFunctions.instance.useFunctionsEmulator(host, 5001);
    } catch (e) {
      // Emulators not running — app still launches (login screen renders).
      debugPrint('Emulator wiring skipped: $e');
    }
  }

  // Background push handler (mobile only).
  if (!kIsWeb) {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  }

  runApp(const PetHealthApp());
}
