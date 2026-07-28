import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/auth_service.dart';
import '../../core/services/firestore_service.dart';
import '../../core/state/auth_controller.dart';
import '../../shared/widgets/common.dart';

/// Self-serve clinic registration (vet panel). Creates the email/password
/// account, then the staff/{uid}, clinics/{id} and vets/{uid} docs. If an
/// earlier attempt died after the account was created, signing in with the
/// same credentials resumes and completes the setup.
class ClinicRegisterScreen extends StatefulWidget {
  const ClinicRegisterScreen({super.key});
  @override
  State<ClinicRegisterScreen> createState() => _ClinicRegisterScreenState();
}

class _ClinicRegisterScreenState extends State<ClinicRegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _clinicName = TextEditingController();
  final _vetName = TextEditingController();
  final _clinicPhone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;

  @override
  void dispose() {
    _clinicName.dispose();
    _vetName.dispose();
    _clinicPhone.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final auth = context.read<AuthService>();
    final db = context.read<FirestoreService>();
    final authCtrl = context.read<AuthController>();
    final email = _email.text.trim();
    final password = _password.text;

    setState(() => _busy = true);
    authCtrl.registering = true;
    try {
      UserCredential cred;
      try {
        cred = await auth.registerWithEmail(email, password);
      } on FirebaseAuthException catch (e) {
        if (e.code != 'email-already-in-use') rethrow;
        // Account exists (e.g. an earlier attempt was interrupted) — sign in
        // and finish the clinic setup below.
        cred = await auth.signInStaff(email, password);
      }
      // registerClinic is idempotent: on a fresh account it writes all three
      // docs; on a resumed one (email-already-in-use above) it completes
      // whatever an interrupted attempt left unfinished.
      await db.registerClinic(
        uid: cred.user!.uid,
        email: email,
        vetName: _vetName.text.trim(),
        clinicName: _clinicName.text.trim(),
        clinicPhone: _clinicPhone.text.trim(),
      );
    } on FirebaseAuthException catch (e) {
      await auth.signOut();
      if (mounted) showSnack(context, e.message ?? 'Registration failed');
    } catch (e) {
      // Don't leave a half-registered session signed in; retrying resumes it.
      await auth.signOut();
      if (mounted) showSnack(context, 'Registration failed: $e');
    } finally {
      authCtrl.registering = false;
      await authCtrl.resolveRole();
      // On success the router redirect lands on the vet panel.
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Register your clinic')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: IconBubble(
                        icon: Icons.add_business_outlined,
                        color: scheme.primary,
                        size: 72,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Bring your clinic aboard',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Set up your clinic and start adding pet records.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: _clinicName,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Clinic name',
                        prefixIcon: Icon(Icons.local_hospital_outlined),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Enter your clinic name'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _vetName,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Your name',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Enter your name'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _clinicPhone,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Clinic phone (optional)',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.username],
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                      validator: (v) {
                        final email = (v ?? '').trim();
                        if (email.isEmpty || !email.contains('@')) {
                          return 'Enter a valid email';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _password,
                      obscureText: _obscure,
                      autofillHints: const [AutofillHints.newPassword],
                      onFieldSubmitted: (_) => _register(),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(_obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined),
                          onPressed: () =>
                              setState(() => _obscure = !_obscure),
                        ),
                      ),
                      validator: (v) => (v == null || v.length < 6)
                          ? 'At least 6 characters'
                          : null,
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _busy ? null : _register,
                      child: _busy
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Create clinic account'),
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
