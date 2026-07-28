import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// Handle for an in-flight phone verification. Native platforms carry a
/// verificationId; web carries the ConfirmationResult from
/// signInWithPhoneNumber (verifyPhoneNumber is not implemented on web).
class PhoneOtpSession {
  final String? _verificationId;
  final ConfirmationResult? _webConfirmation;

  const PhoneOtpSession.native(String verificationId)
      : _verificationId = verificationId,
        _webConfirmation = null;

  const PhoneOtpSession.web(ConfirmationResult confirmation)
      : _verificationId = null,
        _webConfirmation = confirmation;

  Future<UserCredential> confirm(String smsCode) {
    final web = _webConfirmation;
    if (web != null) return web.confirm(smsCode);
    final cred = PhoneAuthProvider.credential(
      verificationId: _verificationId!,
      smsCode: smsCode,
    );
    return FirebaseAuth.instance.signInWithCredential(cred);
  }
}

/// Wraps Firebase Auth. Owners authenticate with Phone/OTP; clinic staff use
/// email/password.
class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authState => _auth.authStateChanges();

  // ---- Phone / OTP (owner) ----

  /// Kicks off phone verification. On Android, [onAutoVerified] may fire
  /// automatically (SMS auto-retrieval). Otherwise [codeSent] provides the
  /// session whose [PhoneOtpSession.confirm] verifies the code.
  Future<void> verifyPhone({
    required String phoneNumber,
    required void Function(PhoneOtpSession session) codeSent,
    required void Function(FirebaseAuthException e) onError,
    void Function(UserCredential credential)? onAutoVerified,
  }) async {
    if (kIsWeb) {
      // Web renders an invisible reCAPTCHA and returns a ConfirmationResult.
      try {
        final confirmation = await _auth.signInWithPhoneNumber(phoneNumber);
        codeSent(PhoneOtpSession.web(confirmation));
      } on FirebaseAuthException catch (e) {
        onError(e);
      }
      return;
    }
    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (PhoneAuthCredential cred) async {
        try {
          final userCred = await _auth.signInWithCredential(cred);
          onAutoVerified?.call(userCred);
        } on FirebaseAuthException catch (e) {
          onError(e);
        }
      },
      verificationFailed: onError,
      codeSent: (String verificationId, int? resendToken) =>
          codeSent(PhoneOtpSession.native(verificationId)),
      codeAutoRetrievalTimeout: (String verificationId) {},
    );
  }

  Future<UserCredential> confirmOtp(PhoneOtpSession session, String smsCode) =>
      session.confirm(smsCode);

  // ---- Email / password (clinic staff) ----

  Future<UserCredential> signInStaff(String email, String password) =>
      _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

  /// Creates the auth account for a new clinic registration.
  Future<UserCredential> registerWithEmail(String email, String password) =>
      _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  Future<void> signOut() => _auth.signOut();
}
