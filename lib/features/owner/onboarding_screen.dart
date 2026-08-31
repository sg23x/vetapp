import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/routing/routes.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/common.dart';

/// Four-screen introduction, shown once after an owner accepts consent.
///
/// The "seen" flag lives on the device rather than the owner record: it is a
/// per-install convenience, not data about the person, so it does not belong in
/// Firestore and needs no consent to store.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  static const _seenKey = 'onboarding_seen_v1';

  static Future<bool> hasSeen() async {
    try {
      return (await SharedPreferences.getInstance()).getBool(_seenKey) ?? false;
    } catch (_) {
      return true; // storage unavailable — never trap someone on the intro
    }
  }

  static Future<void> markSeen() async {
    try {
      await (await SharedPreferences.getInstance()).setBool(_seenKey, true);
    } catch (_) {
      // Not worth surfacing: the worst case is seeing the intro twice.
    }
  }

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _Page {
  final IconData icon;
  final String title;
  final String body;
  const _Page(this.icon, this.title, this.body);
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _index = 0;

  static const _pages = <_Page>[
    _Page(
      Icons.verified_outlined,
      'Your vet keeps it up to date',
      'Every vaccination, medicine and visit is entered by your clinic — not '
          'by you. That is what makes this record trustworthy when a boarding '
          'kennel, groomer or another vet asks for it.',
    ),
    _Page(
      Icons.notifications_active_outlined,
      'We’ll tell you what’s due',
      'Vaccinations, deworming and medicine doses all come with reminders, so '
          'nothing quietly lapses. Tap a reminder to book straight in.',
    ),
    _Page(
      Icons.qr_code_2_rounded,
      'One card, always with you',
      'Your pet’s Digital Pet ID has a QR code anyone can scan — no app, no '
          'login. It works offline too, for when you’re at the kennel with no '
          'signal.',
    ),
    _Page(
      Icons.pets_rounded,
      'Add your first pet',
      'Name, breed and birthday is enough to start. Your clinic fills in the '
          'medical history from there.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await OnboardingScreen.markSeen();
    if (mounted) context.go(Routes.home);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accents = context.accents;
    final isLast = _index == _pages.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: TextButton(
                      onPressed: _finish,
                      child: const Text('Skip'),
                    ),
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: _pages.length,
                    onPageChanged: (i) => setState(() => _index = i),
                    itemBuilder: (context, i) {
                      final p = _pages[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            HeroPanel(
                              padding: const EdgeInsets.all(30),
                              borderRadius: const BorderRadius.all(
                                  Radius.circular(28)),
                              child: Icon(p.icon,
                                  size: 64, color: accents.onHero),
                            ),
                            const SizedBox(height: 32),
                            Text(
                              p.title,
                              textAlign: TextAlign.center,
                              style:
                                  Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              p.body,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                height: 1.55,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(28, 8, 28, 28),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < _pages.length; i++)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 3),
                              height: 7,
                              width: i == _index ? 22 : 7,
                              decoration: BoxDecoration(
                                color: i == _index
                                    ? scheme.primary
                                    : scheme.outlineVariant,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: isLast
                              ? _finish
                              : () => _controller.nextPage(
                                    duration:
                                        const Duration(milliseconds: 260),
                                    curve: Curves.easeOut,
                                  ),
                          child: Text(isLast ? 'Get started' : 'Next'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
