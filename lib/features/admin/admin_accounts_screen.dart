import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/suspension.dart';
import '../../core/services/firestore_service.dart';
import '../../core/state/auth_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_format.dart';
import '../../shared/widgets/common.dart';

/// Admin account console — block or restore any owner or staff account.
///
/// A block writes suspensions/{uid}, which firestore.rules checks on every
/// write in the app. That means a blocked account is genuinely stopped at the
/// server, not merely hidden from in the UI. Blocks are recorded in the audit
/// trail like any other change.
class AdminAccountsScreen extends StatefulWidget {
  const AdminAccountsScreen({super.key});
  @override
  State<AdminAccountsScreen> createState() => _AdminAccountsScreenState();
}

class _AdminAccountsScreenState extends State<AdminAccountsScreen> {
  final _search = TextEditingController();
  String _filter = 'all'; // all | blocked | staff | owner

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(ManagedAccount a) {
    if (_filter == 'blocked' && !a.isBlocked) return false;
    if (_filter == 'staff' && !a.isStaff) return false;
    if (_filter == 'owner' && a.isStaff) return false;
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return true;
    return a.displayName.toLowerCase().contains(q) ||
        a.contact.toLowerCase().contains(q);
  }

  Future<void> _block(ManagedAccount a) async {
    final result = await showDialog<_BlockChoice>(
      context: context,
      builder: (_) => _BlockDialog(account: a),
    );
    if (result == null || !mounted) return;
    final auth = context.read<AuthController>();
    final db = context.read<FirestoreService>();
    try {
      await db.suspendAccount(
        uid: a.uid,
        reason: result.reason,
        until: result.until,
        byUid: auth.user?.uid ?? '',
        byName: auth.user?.email ?? '',
      );
      if (mounted) showSnack(context, 'Blocked ${a.displayName}');
    } catch (e) {
      if (mounted) showSnack(context, 'Could not block: $e');
    }
  }

  Future<void> _restore(ManagedAccount a) async {
    final db = context.read<FirestoreService>();
    try {
      await db.liftSuspension(a.uid);
      if (mounted) showSnack(context, 'Restored ${a.displayName}');
    } catch (e) {
      if (mounted) showSnack(context, 'Could not restore: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = context.read<FirestoreService>();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Accounts')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: StreamBuilder<List<ManagedAccount>>(
            stream: db.streamManagedAccounts(),
            builder: (context, snap) {
              if (snap.hasError) return ErrorView(error: snap.error);
              if (!snap.hasData) return const LoadingView();
              final all = snap.data!;
              final shown = all.where(_matches).toList();
              final blocked = all.where((a) => a.isBlocked).length;

              return Column(
                children: [
                  _header(context, all.length, blocked),
                  _filters(context),
                  Expanded(
                    child: shown.isEmpty
                        ? const EmptyView(
                            icon: Icons.group_outlined,
                            message: 'No accounts match these filters.',
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            itemCount: shown.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, i) =>
                                _row(context, shown[i], scheme),
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, int total, int blocked) {
    final accents = context.accents;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Entrance(
        child: HeroPanel(
          padding: const EdgeInsets.all(20),
          borderRadius: const BorderRadius.all(Radius.circular(24)),
          child: Row(
            children: [
              Container(
                height: 46,
                width: 46,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.manage_accounts_outlined,
                    color: accents.onHero, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Accounts',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(color: accents.onHero)),
                    const SizedBox(height: 3),
                    Text(
                      '$total accounts · $blocked currently blocked',
                      style:
                          TextStyle(color: accents.onHeroMuted, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _filters(BuildContext context) => Padding(
        padding: const EdgeInsets.all(16),
        child: Entrance(
          index: 1,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'all', label: Text('All')),
                      ButtonSegment(value: 'staff', label: Text('Clinic')),
                      ButtonSegment(value: 'owner', label: Text('Owners')),
                      ButtonSegment(value: 'blocked', label: Text('Blocked')),
                    ],
                    selected: {_filter},
                    onSelectionChanged: (s) =>
                        setState(() => _filter = s.first),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Search by name, phone or email',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _row(BuildContext context, ManagedAccount a, ColorScheme scheme) {
    final color = a.isBlocked
        ? scheme.error
        : (a.isStaff ? scheme.primary : scheme.tertiary);
    final s = a.suspension;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            IconBubble(
              icon: a.isBlocked
                  ? Icons.block
                  : (a.isStaff
                      ? Icons.medical_services_outlined
                      : Icons.person_outline),
              color: color,
              size: 40,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.displayName,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(
                    a.contact.isEmpty ? a.uid : a.contact,
                    style: TextStyle(
                        fontSize: 12.5, color: scheme.onSurfaceVariant),
                  ),
                  if (a.isBlocked && s != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      s.isIndefinite
                          ? 'Blocked indefinitely${s.reason.isEmpty ? '' : ' — ${s.reason}'}'
                          : 'Blocked until ${fmtDate(s.until)}'
                              '${s.reason.isEmpty ? '' : ' — ${s.reason}'}',
                      style: TextStyle(fontSize: 12, color: scheme.error),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            StatusPill(
              label: a.isStaff ? 'Clinic' : 'Owner',
              color: a.isStaff ? scheme.primary : scheme.tertiary,
            ),
            const SizedBox(width: 6),
            a.isBlocked
                ? TextButton(
                    onPressed: () => _restore(a),
                    child: const Text('Restore'),
                  )
                : TextButton(
                    onPressed: () => _block(a),
                    style: TextButton.styleFrom(foregroundColor: scheme.error),
                    child: const Text('Block'),
                  ),
          ],
        ),
      ),
    );
  }
}

class _BlockChoice {
  final String reason;
  final DateTime? until;
  const _BlockChoice(this.reason, this.until);
}

class _BlockDialog extends StatefulWidget {
  final ManagedAccount account;
  const _BlockDialog({required this.account});
  @override
  State<_BlockDialog> createState() => _BlockDialogState();
}

class _BlockDialogState extends State<_BlockDialog> {
  final _reason = TextEditingController();
  int _days = 7; // 0 = indefinite

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Block ${widget.account.displayName}?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'They stay signed in but cannot add or change anything until the '
            'block is lifted. Their existing records are untouched.',
            style: TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<int>(
            initialValue: _days,
            decoration: const InputDecoration(labelText: 'Duration'),
            items: const [
              DropdownMenuItem(value: 1, child: Text('1 day')),
              DropdownMenuItem(value: 7, child: Text('7 days')),
              DropdownMenuItem(value: 30, child: Text('30 days')),
              DropdownMenuItem(value: 0, child: Text('Until I lift it')),
            ],
            onChanged: (v) => setState(() => _days = v ?? 7),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reason,
            decoration: const InputDecoration(
              labelText: 'Reason (shown to them)',
              hintText: 'e.g. Suspected duplicate records',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            _BlockChoice(
              _reason.text.trim(),
              _days == 0 ? null : DateTime.now().add(Duration(days: _days)),
            ),
          ),
          child: const Text('Block'),
        ),
      ],
    );
  }
}
