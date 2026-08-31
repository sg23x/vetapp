import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_copy.dart';
import '../../core/models/owner.dart';
import '../../core/services/firestore_service.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/locale_controller.dart';
import '../../core/state/auth_controller.dart';
import '../../shared/widgets/common.dart';
import '../../shared/widgets/feedback_button.dart';

/// Settings (spec 5.11). Profile is read-only — contact clinic to change.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _pickLanguage(BuildContext context) async {
    final ctrl = context.read<LocaleController>();
    final choice = await showDialog<String>(
      context: context,
      builder: (_) => SimpleDialog(
        title: Text(L.of(context).t('settings.language')),
        children: [
          for (final entry in const [
            ('system', 'Match my phone'),
            ('en', 'English'),
            ('hi', 'हिन्दी'),
          ])
            ListTile(
              leading: Icon(
                ctrl.languageCode == entry.$1
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: Text(entry.$2),
              onTap: () => Navigator.pop(context, entry.$1),
            ),
        ],
      ),
    );
    if (choice != null) await ctrl.setLanguage(choice);
  }

  Future<void> _open(BuildContext context, String url) async {
    // In-app legal pages start with '/'; hosted pages open in the browser.
    if (url.startsWith('/')) {
      context.push(url);
      return;
    }
    if (!await launchUrl(Uri.parse(url),
        mode: LaunchMode.externalApplication)) {
      if (context.mounted) showSnack(context, 'Could not open the link');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthController>();
    final db = context.read<FirestoreService>();
    final uid = auth.user?.uid;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(L.of(context).t('settings.title')),
        actions: const [FeedbackButton(screen: 'Owner settings')],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (uid != null)
            Entrance(
              child: StreamBuilder<Owner?>(
                stream: db.streamOwner(uid),
                builder: (context, snap) {
                  final owner = snap.data;
                  final name =
                      (owner?.name ?? '').isEmpty ? 'Pet parent' : owner!.name;
                  final phone = owner?.phone.isNotEmpty == true
                      ? owner!.phone
                      : (auth.user?.phoneNumber ?? '—');
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const BrandMark(size: 52),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(name,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge),
                                    const SizedBox(height: 2),
                                    Text(
                                      phone,
                                      style: TextStyle(
                                        color: scheme.onSurfaceVariant,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'To change your name or phone, contact your clinic.',
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          const SizedBox(height: 14),
          Entrance(
            index: 1,
            child: Card(
              child: ListTile(
                leading: IconBubble(
                    icon: Icons.translate_rounded,
                    color: scheme.primary,
                    size: 40),
                title: Text(L.of(context).t('settings.language')),
                subtitle: Text(
                  L.languageNames[context.watch<LocaleController>()
                          .languageCode] ??
                      'Match my phone',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _pickLanguage(context),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Entrance(
            index: 2,
            child: Card(
              child: Column(
                children: [
                  ListTile(
                    leading: IconBubble(
                        icon: Icons.privacy_tip_outlined,
                        color: scheme.primary,
                        size: 40),
                    title: Text(L.of(context).t('settings.privacy')),
                    trailing: const Icon(Icons.open_in_new, size: 18),
                    onTap: () => _open(context, AppCopy.privacyPolicyUrl),
                  ),
                  Divider(
                      height: 1,
                      indent: 70,
                      color: scheme.outlineVariant.withValues(alpha: 0.5)),
                  ListTile(
                    leading: IconBubble(
                        icon: Icons.description_outlined,
                        color: scheme.primary,
                        size: 40),
                    title: Text(L.of(context).t('settings.terms')),
                    trailing: const Icon(Icons.open_in_new, size: 18),
                    onTap: () => _open(context, AppCopy.termsUrl),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Entrance(
            index: 2,
            child: Card(
              child: ListTile(
                leading: IconBubble(
                    icon: Icons.logout, color: scheme.error, size: 40),
                title: Text('Log out',
                    style: TextStyle(
                        color: scheme.error, fontWeight: FontWeight.w700)),
                onTap: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Log out?'),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Cancel')),
                        FilledButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Log out')),
                      ],
                    ),
                  );
                  if (confirmed == true) await auth.signOut();
                },
              ),
            ),
          ),
          const SizedBox(height: 28),
          Text(
            '${AppCopy.appName} · made with ♥ for pets',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }
}
