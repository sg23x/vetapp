import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/routing/routes.dart';
import '../../core/services/auth_service.dart';
import '../../shared/widgets/common.dart';

/// OTP verification (spec 5.1). On success, the AuthController + router redirect
/// move the user to consent/home automatically.
class OtpScreen extends StatefulWidget {
  final PhoneOtpSession? session;
  final String phone;
  const OtpScreen({
    super.key,
    required this.session,
    required this.phone,
  });

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _code = TextEditingController();
  bool _verifying = false;
  bool _resending = false;
  late PhoneOtpSession? _session = widget.session;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final session = _session;
    if (session == null) return;
    final auth = context.read<AuthService>();
    final code = _code.text.trim();
    if (code.length < 6) {
      showSnack(context, 'Enter the 6-digit code');
      return;
    }
    setState(() => _verifying = true);
    try {
      await auth.confirmOtp(session, code);
      // Router redirect (via AuthController) navigates away from here.
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => _verifying = false);
      showSnack(context, e.message ?? 'Invalid code');
    }
  }

  Future<void> _resend() async {
    final auth = context.read<AuthService>();
    setState(() => _resending = true);
    await auth.verifyPhone(
      phoneNumber: widget.phone,
      codeSent: (session) {
        if (!mounted) return;
        setState(() {
          _session = session;
          _resending = false;
        });
        showSnack(context, 'Code re-sent to ${widget.phone}');
      },
      onError: (e) {
        if (!mounted) return;
        setState(() => _resending = false);
        showSnack(context, e.message ?? 'Could not resend code');
      },
      onAutoVerified: (_) {/* router redirect handles navigation */},
    );
  }

  @override
  Widget build(BuildContext context) {
    // Session is lost on a web page reload — send the user back to start over.
    if (_session == null && widget.phone.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Verify')),
        body: EmptyView(
          icon: Icons.timer_off_outlined,
          message: 'This verification session has expired.',
          action: FilledButton(
            onPressed: () => context.go(Routes.login),
            child: const Text('Start again'),
          ),
        ),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Verify')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Entrance(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: IconBubble(
                        icon: Icons.sms_outlined,
                        color: scheme.primary,
                        size: 72,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Check your messages',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Enter the 6-digit code sent to\n${widget.phone}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 28),
                    TextField(
                      controller: _code,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      maxLength: 6,
                      autofocus: true,
                      style: const TextStyle(
                        fontSize: 30,
                        letterSpacing: 12,
                        fontWeight: FontWeight.w700,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly
                      ],
                      onSubmitted: (_) => _verify(),
                      decoration:
                          const InputDecoration(counterText: '', hintText: '······'),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed:
                          (_verifying || _session == null) ? null : _verify,
                      child: _verifying
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Verify'),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _resending ? null : _resend,
                      child: Text(_resending ? 'Sending…' : 'Resend code'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
