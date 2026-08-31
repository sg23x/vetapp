import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_copy.dart';
import '../../core/services/firestore_service.dart';
import '../../core/state/auth_controller.dart';
import '../../core/routing/routes.dart';
import '../owner/onboarding_screen.dart';
import '../../shared/widgets/common.dart';

/// DPDP consent, shown on first login (spec 5.2). Cannot proceed without agreeing.
class ConsentScreen extends StatefulWidget {
  const ConsentScreen({super.key});
  @override
  State<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends State<ConsentScreen> {
  bool _saving = false;

  Future<void> _agree() async {
    final authCtrl = context.read<AuthController>();
    final db = context.read<FirestoreService>();
    final uid = authCtrl.user?.uid;
    if (uid == null) return;
    setState(() => _saving = true);
    try {
      await db.giveConsent(uid);
      // Show the intro once, to first-time owners only. refreshOwner() clears
      // needsConsent, so without this push the router would go straight home.
      final firstTime = !await OnboardingScreen.hasSeen();
      await authCtrl.refreshOwner();
      if (firstTime && mounted) context.go(Routes.onboarding);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showSnack(context, 'Could not save consent: $e');
    }
  }

  Future<void> _openPrivacy() async {
    // A leading '/' means the policy is served in-app; anything else is a
    // hosted page and opens in the browser.
    final url = AppCopy.privacyPolicyUrl;
    if (url.startsWith('/')) {
      context.push(url);
      return;
    }
    if (!await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) {
      if (mounted) showSnack(context, 'Could not open the privacy policy');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Entrance(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: IconBubble(
                        icon: Icons.privacy_tip_outlined,
                        color: scheme.primary,
                        size: 72,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      AppCopy.consentTitle,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 20),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Text(
                          AppCopy.consentBody,
                          style: TextStyle(
                              color: scheme.onSurfaceVariant, height: 1.55),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _openPrivacy,
                      child: const Text('Read the full Privacy Policy'),
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _saving ? null : _agree,
                      child: _saving
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text(AppCopy.consentAgree),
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
