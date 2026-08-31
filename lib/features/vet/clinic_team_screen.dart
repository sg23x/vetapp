import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/models/staff_member.dart';
import '../../core/services/firestore_service.dart';
import '../../core/state/auth_controller.dart';
import '../../shared/widgets/common.dart';

/// Clinic team — who works here and what they may do.
///
/// Only a clinic admin can open this. New staff join by entering the clinic's
/// invite code at signup; that code lives in a collection no client can read,
/// so holding it is the proof of invitation. A receptionist can add and edit
/// records but cannot delete them or change the team.
class ClinicTeamScreen extends StatefulWidget {
  const ClinicTeamScreen({super.key});
  @override
  State<ClinicTeamScreen> createState() => _ClinicTeamScreenState();
}

class _ClinicTeamScreenState extends State<ClinicTeamScreen> {
  String? _code;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadCode();
  }

  Future<void> _loadCode() async {
    final clinicId = context.read<AuthController>().clinicId;
    if (clinicId == null) return;
    final code = await context.read<FirestoreService>().ensureJoinCode(clinicId);
    if (mounted) setState(() => _code = code);
  }

  Future<void> _rotate() async {
    final clinicId = context.read<AuthController>().clinicId;
    if (clinicId == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('New invite code?'),
        content: const Text(
          'The current code stops working immediately. Anyone mid-signup with '
          'the old code will need the new one. Staff already on the team are '
          'unaffected.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Generate')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final code =
          await context.read<FirestoreService>().rotateJoinCode(clinicId);
      if (mounted) setState(() => _code = code);
    } catch (e) {
      if (mounted) showSnack(context, 'Could not generate a code: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setRole(StaffMember m, String role) async {
    try {
      await context.read<FirestoreService>().setStaffRole(m.uid, role);
      if (mounted) showSnack(context, '${m.displayName} is now a ${role == StaffMember.roleAdmin ? 'clinic admin' : 'receptionist'}');
    } catch (e) {
      if (mounted) showSnack(context, 'Could not change the role: $e');
    }
  }

  Future<void> _remove(StaffMember m) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Remove ${m.displayName}?'),
        content: const Text(
          'They lose access to this clinic immediately. Their login still '
          'exists, and the records they entered are untouched.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Remove')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await context.read<FirestoreService>().removeStaff(m.uid);
    } catch (e) {
      if (mounted) showSnack(context, 'Could not remove: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final db = context.read<FirestoreService>();
    final scheme = Theme.of(context).colorScheme;
    final clinicId = auth.clinicId;

    if (clinicId == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Team')),
        body: const EmptyView(
          icon: Icons.groups_outlined,
          message: 'This account is not linked to a clinic.',
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Clinic team')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Entrance(child: _inviteCard(context, scheme)),
              const SizedBox(height: 18),
              Text('Who works here',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 10),
              StreamBuilder<List<StaffMember>>(
                stream: db.streamClinicStaff(clinicId),
                builder: (context, snap) {
                  if (snap.hasError) return ErrorView(error: snap.error);
                  if (!snap.hasData) return const LoadingView();
                  final team = snap.data!;
                  if (team.isEmpty) {
                    return const EmptyView(
                        icon: Icons.groups_outlined,
                        message: 'Nobody else has joined yet.');
                  }
                  return Column(
                    children: [
                      for (var i = 0; i < team.length; i++) ...[
                        if (i > 0) const SizedBox(height: 8),
                        Entrance(
                          index: i,
                          child: _memberRow(
                              context, team[i], auth, scheme),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _inviteCard(BuildContext context, ColorScheme scheme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconBubble(
                    icon: Icons.key_outlined, color: scheme.primary, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Invite code',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                        'Give this to a new colleague. They enter it when '
                        'creating their login and join as a receptionist.',
                        style: TextStyle(
                            fontSize: 12.5, color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _code ?? '······',
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 6,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton.filledTonal(
                  tooltip: 'Copy',
                  onPressed: _code == null
                      ? null
                      : () {
                          Clipboard.setData(ClipboardData(text: _code!));
                          showSnack(context, 'Invite code copied');
                        },
                  icon: const Icon(Icons.copy_outlined),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: _busy ? null : _rotate,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Generate a new code'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _memberRow(BuildContext context, StaffMember m, AuthController auth,
      ColorScheme scheme) {
    final isSelf = m.uid == auth.user?.uid;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            IconBubble(
              icon: m.isClinicAdmin
                  ? Icons.shield_outlined
                  : Icons.support_agent_outlined,
              color: m.isClinicAdmin ? scheme.primary : scheme.tertiary,
              size: 40,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(isSelf ? '${m.displayName} (you)' : m.displayName,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(m.email,
                      style: TextStyle(
                          fontSize: 12.5, color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
            StatusPill(
              label: m.roleLabel,
              color: m.isClinicAdmin ? scheme.primary : scheme.tertiary,
            ),
            if (!isSelf)
              PopupMenuButton<String>(
                tooltip: 'Change',
                onSelected: (v) {
                  if (v == 'remove') {
                    _remove(m);
                  } else {
                    _setRole(m, v);
                  }
                },
                itemBuilder: (_) => [
                  if (!m.isClinicAdmin)
                    const PopupMenuItem(
                        value: StaffMember.roleAdmin,
                        child: Text('Make clinic admin')),
                  if (m.isClinicAdmin)
                    const PopupMenuItem(
                        value: StaffMember.roleReceptionist,
                        child: Text('Change to receptionist')),
                  const PopupMenuItem(
                      value: 'remove', child: Text('Remove from clinic')),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
