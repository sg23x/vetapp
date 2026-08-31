import 'package:flutter/material.dart';

import '../../core/constants/app_copy.dart';
import '../../core/constants/legal_text.dart';

/// In-app Privacy Policy and Terms of Service.
///
/// Hosting these inside the app rather than at an external URL means the
/// consent screen can never link somewhere that does not exist — which was the
/// case while both URLs pointed at example.com.
///
/// The text is a DRAFT written to the shape DPDP expects. It has not been
/// reviewed by a lawyer, and the banner at the top of each page says so in
/// terms a user would understand. Replace [LegalText] with your lawyer's
/// wording and delete the banner by setting [LegalText.reviewed] to true.
class LegalScreen extends StatelessWidget {
  final bool privacy;
  const LegalScreen({super.key, required this.privacy});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final doc = privacy ? LegalText.privacy : LegalText.terms;
    final title = privacy ? 'Privacy Policy' : 'Terms of Service';

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
            children: [
              if (!LegalText.reviewed)
                Container(
                  margin: const EdgeInsets.only(bottom: 22),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: scheme.error, width: 1),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.gavel_outlined, color: scheme.error, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Draft — not yet reviewed by a lawyer',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: scheme.onErrorContainer,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'This wording is a working draft written to the '
                              'shape India’s DPDP Act expects. It must be '
                              'reviewed and replaced by a qualified lawyer '
                              'before this app is offered to the public.',
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.45,
                                color: scheme.onErrorContainer,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              Text(
                'Last updated ${LegalText.lastUpdated}',
                style:
                    TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 18),
              for (final section in doc) ...[
                Text(
                  section.heading,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  section.body,
                  style: const TextStyle(height: 1.6, fontSize: 14.5),
                ),
                const SizedBox(height: 22),
              ],
              const Divider(),
              const SizedBox(height: 12),
              Text(
                'Questions or a request to delete your data: '
                '${AppCopy.grievanceEmail}',
                style: TextStyle(
                    fontSize: 13, color: scheme.onSurfaceVariant, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
