import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/strings.dart';
import '../../core/constants/analytics_events.dart';
import '../../core/routing/routes.dart';
import '../../core/services/analytics_service.dart';
import '../../core/services/firestore_service.dart';
import '../../core/state/auth_controller.dart';
import '../../core/utils/date_format.dart';
import '../../shared/due_status.dart';
import '../../shared/widgets/common.dart';
import 'reminder_item.dart';

/// Aggregated upcoming due items across all of the owner's pets (spec 5.10).
class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});
  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  late Future<List<ReminderItem>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<ReminderItem>> _load() async {
    final db = context.read<FirestoreService>();
    final uid = context.read<AuthController>().user!.uid;
    final pets = await db.getPetsForOwner(uid);
    return RemindersRepository(db).forPets(pets);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(L.of(context).t('reminders.title'))),
      body: FutureBuilder<List<ReminderItem>>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) return ErrorView(error: snap.error);
          if (!snap.hasData) return const LoadingView();
          final items = snap.data!;
          if (items.isEmpty) {
            return const EmptyView(
                icon: Icons.notifications_none,
                message:
                    'Nothing due right now.\nWe’ll nudge you when something is.');
          }
          final overdue = items
              .where((r) => dueStatusFor(r.dueDate) == DueStatus.overdue)
              .toList();
          final upcoming = items
              .where((r) => dueStatusFor(r.dueDate) != DueStatus.overdue)
              .toList();
          var index = 0;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              if (overdue.isNotEmpty) ...[
                _SectionLabel(
                    label: 'Needs attention', count: overdue.length),
                for (final r in overdue) ...[
                  Entrance(index: index++, child: _ReminderCard(item: r)),
                  const SizedBox(height: 10),
                ],
              ],
              if (upcoming.isNotEmpty) ...[
                if (overdue.isNotEmpty) const SizedBox(height: 8),
                _SectionLabel(label: 'Coming up', count: upcoming.length),
                for (final r in upcoming) ...[
                  Entrance(index: index++, child: _ReminderCard(item: r)),
                  const SizedBox(height: 10),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;
  final int count;
  const _SectionLabel({required this.label, required this.count});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
      child: Row(
        children: [
          Text(label, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReminderCard extends StatelessWidget {
  final ReminderItem item;
  const _ReminderCard({required this.item});

  IconData get _icon {
    switch (item.kind) {
      case ReminderKind.vaccination:
        return Icons.vaccines_outlined;
      case ReminderKind.deworming:
        return Icons.bug_report_outlined;
      case ReminderKind.medication:
        return Icons.medication_outlined;
      case ReminderKind.visit:
        return Icons.event_available_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = dueColor(dueStatusFor(item.dueDate), scheme);
    final isVisit = item.kind == ReminderKind.visit;
    return Card(
      child: InkWell(
        onTap: () {
          if (isVisit) {
            context
                .read<AnalyticsService>()
                .log(AnalyticsEvents.visitReminderTapped);
            context.push(Routes.bookAppointment(item.petId));
          } else {
            context.push(Routes.health(item.petId));
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              IconBubble(icon: _icon, color: color, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${item.petName} · ${item.kindLabel}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${item.title} — ${fmtDate(item.dueDate)}',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    StatusPill(
                      label: dueRelativeLabel(item.dueDate),
                      color: color,
                      icon: isVisit
                          ? Icons.event_available_outlined
                          : Icons.schedule_rounded,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.outline),
            ],
          ),
        ),
      ),
    );
  }
}
