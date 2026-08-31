import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/audit_log.dart';
import 'package:go_router/go_router.dart';

import '../../core/routing/routes.dart';
import '../../core/services/firestore_service.dart';
import '../../core/state/auth_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_format.dart';
import '../../shared/widgets/common.dart';

/// Admin audit console — a live feed of every record written from either the
/// owner app or the vet panel.
///
/// The feed is a Firestore snapshot stream, so entries appear as they happen
/// with no refresh. Filtering is client-side over the streamed window, which
/// keeps it instant and avoids needing a composite index per filter
/// combination (the same approach the vet search uses).
class AdminAuditScreen extends StatefulWidget {
  const AdminAuditScreen({super.key});
  @override
  State<AdminAuditScreen> createState() => _AdminAuditScreenState();
}

class _AdminAuditScreenState extends State<AdminAuditScreen> {
  String _role = 'all'; // all | owner | staff
  String _action = 'all'; // all | create | update
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(AuditLog e) {
    if (_role != 'all' && e.actorRole != _role) return false;
    if (_action != 'all' && e.action != _action) return false;
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return true;
    return e.summary.toLowerCase().contains(q) ||
        (e.petName ?? '').toLowerCase().contains(q) ||
        e.actorLabel.toLowerCase().contains(q) ||
        e.collection.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final db = context.read<FirestoreService>();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Audit Console'),
        actions: [
          IconButton(
            tooltip: 'Feedback',
            icon: const Icon(Icons.inbox_outlined),
            onPressed: () => context.push(Routes.adminFeedback),
          ),
          IconButton(
            tooltip: 'Accounts',
            icon: const Icon(Icons.manage_accounts_outlined),
            onPressed: () => context.push(Routes.adminAccounts),
          ),
          IconButton(
            tooltip: 'Vet panel',
            icon: const Icon(Icons.medical_services_outlined),
            onPressed: () => context.push(Routes.vetHome),
          ),
          IconButton(
            tooltip: 'Log out',
            icon: const Icon(Icons.logout),
            onPressed: () => context.read<AuthController>().signOut(),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: StreamBuilder<List<AuditLog>>(
            stream: db.streamAuditLogs(),
            builder: (context, snap) {
              if (snap.hasError) return ErrorView(error: snap.error);
              if (!snap.hasData) return const LoadingView();
              final all = snap.data!;
              final shown = all.where(_matches).toList();

              return Column(
                children: [
                  _header(context, all, shown.length),
                  _filters(context),
                  Expanded(
                    child: shown.isEmpty
                        ? const EmptyView(
                            icon: Icons.history,
                            message: 'No activity matches these filters yet.',
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            itemCount: shown.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, i) =>
                                _entry(context, shown[i], scheme),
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

  Widget _header(BuildContext context, List<AuditLog> all, int shownCount) {
    final accents = context.accents;
    final staff = all.where((e) => e.byStaff).length;
    final owners = all.where((e) => e.byOwner).length;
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
                child: Icon(Icons.shield_outlined,
                    color: accents.onHero, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Live activity',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(color: accents.onHero),
                        ),
                        const SizedBox(width: 10),
                        _liveDot(accents.onHero),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$shownCount shown · ${all.length} recent events '
                      '· $staff by clinic · $owners by owners',
                      style: TextStyle(
                          color: accents.onHeroMuted, fontSize: 13),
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

  Widget _liveDot(Color color) => Container(
        height: 8,
        width: 8,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.85),
          shape: BoxShape.circle,
        ),
      );

  Widget _filters(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Entrance(
        index: 1,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'all', label: Text('Everyone')),
                        ButtonSegment(value: 'staff', label: Text('Clinic')),
                        ButtonSegment(value: 'owner', label: Text('Owners')),
                        ButtonSegment(value: 'admin', label: Text('Admin')),
                      ],
                      selected: {_role},
                      onSelectionChanged: (s) =>
                          setState(() => _role = s.first),
                    ),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'all', label: Text('All')),
                        ButtonSegment(value: 'create', label: Text('Added')),
                        ButtonSegment(value: 'update', label: Text('Changed')),
                      ],
                      selected: {_action},
                      onSelectionChanged: (s) =>
                          setState(() => _action = s.first),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'Filter by pet, person or record type',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _entry(BuildContext context, AuditLog e, ColorScheme scheme) {
    final isCreate = e.action == AuditLog.actionCreate;
    final color = e.byAdmin
        ? scheme.error
        : (e.byStaff ? scheme.primary : scheme.tertiary);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconBubble(
              icon: isCreate ? Icons.add_circle_outline : Icons.edit_outlined,
              color: color,
              size: 38,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    e.summary,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [
                      e.actorLabel,
                      e.byAdmin ? 'admin' : (e.byStaff ? 'clinic' : 'owner'),
                      if ((e.petName ?? '').isNotEmpty) 'on ${e.petName}',
                    ].join(' · '),
                    style: TextStyle(
                        fontSize: 12.5, color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                StatusPill(
                  label: e.byAdmin
                      ? 'Admin'
                      : (e.byStaff ? 'Clinic' : 'Owner'),
                  color: color,
                ),
                const SizedBox(height: 6),
                Text(
                  e.at == null ? 'just now' : fmtDateTime(e.at),
                  style: TextStyle(
                      fontSize: 11.5, color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
