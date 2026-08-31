import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/strings.dart';
import '../../core/constants/app_copy.dart';
import '../../core/routing/routes.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/common.dart';

/// Owner login via phone number → OTP (spec 5.1).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phone = TextEditingController(text: '+91 ');
  bool _sending = false;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    final auth = context.read<AuthService>();
    final phone = _phone.text.replaceAll(RegExp(r'\s'), '').trim();
    if (!phone.startsWith('+') || phone.length < 11) {
      showSnack(context, 'Enter your number with country code, e.g. +9198…');
      return;
    }
    setState(() => _sending = true);
    await auth.verifyPhone(
      phoneNumber: phone,
      codeSent: (session) {
        if (!mounted) return;
        setState(() => _sending = false);
        context.push(
          Routes.otp,
          extra: {'session': session, 'phone': phone},
        );
      },
      onError: (FirebaseAuthException e) {
        if (!mounted) return;
        setState(() => _sending = false);
        showSnack(context, e.message ?? 'Verification failed');
      },
      onAutoVerified: (_) {/* router redirect handles navigation */},
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accents = context.accents;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Entrance(
                    child: HeroPanel(
                      padding: const EdgeInsets.fromLTRB(26, 30, 26, 30),
                      borderRadius:
                          const BorderRadius.all(Radius.circular(32)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                height: 44,
                                width: 44,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(Icons.pets_rounded,
                                    color: accents.onHero, size: 24),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                AppCopy.appName,
                                style: TextStyle(
                                  color: accents.onHero,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 26),
                          Text(
                            'Every wag,\nevery whisker,\nlooked after.',
                            style: Theme.of(context)
                                .textTheme
                                .displaySmall
                                ?.copyWith(color: accents.onHero),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Vaccinations, reminders and a shareable '
                            'Pet ID — kept in sync with your clinic.',
                            style: TextStyle(
                              color: accents.onHeroMuted,
                              height: 1.5,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Entrance(
                    index: 2,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(L.of(context).t('login.title'),
                                style:
                                    Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 14),
                            TextField(
                              controller: _phone,
                              keyboardType: TextInputType.phone,
                              onSubmitted: (_) =>
                                  _sending ? null : _sendOtp(),
                              decoration: const InputDecoration(
                                labelText: 'Phone number',
                                prefixIcon: Icon(Icons.phone_outlined),
                              ),
                            ),
                            const SizedBox(height: 14),
                            FilledButton(
                              onPressed: _sending ? null : _sendOtp,
                              child: _sending
                                  ? const SizedBox(
                                      height: 22,
                                      width: 22,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    )
                                  : const Text('Send OTP'),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'We’ll text you a one-time code to sign in.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Entrance(
                    index: 4,
                    child: TextButton.icon(
                      onPressed: () => context.push(Routes.vetLogin),
                      icon: const Icon(Icons.medical_services_outlined,
                          size: 18),
                      label: Text(L.of(context).t('login.staffLink')),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
