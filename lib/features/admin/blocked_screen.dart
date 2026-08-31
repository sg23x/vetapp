import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/state/auth_controller.dart';
import '../../core/utils/date_format.dart';
import '../../shared/widgets/common.dart';

/// Shown to an account an admin has blocked.
///
/// The block is enforced by firestore.rules, so this screen is an explanation
/// rather than the barrier itself — it exists so a blocked user sees why their
/// account is restricted and until when, instead of writes failing silently.
class BlockedScreen extends StatelessWidget {
  const BlockedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final s = auth.suspension;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconBubble(
                    icon: Icons.lock_outline,
                    color: scheme.error,
                    size: 76,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Account paused',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    s == null || s.isIndefinite
                        ? 'Your account has been paused by an administrator. '
                            'You can still sign in, but you cannot add or '
                            'change records for now.'
                        : 'Your account is paused until '
                            '${fmtDate(s.until)}. You can still sign in, but '
                            'you cannot add or change records until then.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  if (s != null && s.reason.trim().isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Reason given',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(s.reason),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  Text(
                    'Your pets’ records are safe and unchanged. Contact your '
                    'clinic if you think this is a mistake.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 12.5, color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 20),
                  OutlinedButton.icon(
                    onPressed: () => context.read<AuthController>().signOut(),
                    icon: const Icon(Icons.logout),
                    label: const Text('Log out'),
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
