import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/i18n/strings.dart';
import '../../core/constants/analytics_events.dart';
import '../../core/models/appointment.dart';
import '../../core/models/teleconsultation.dart';
import '../../core/services/analytics_service.dart';
import '../../core/services/firestore_service.dart';
import '../../core/state/auth_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_format.dart';
import '../../shared/widgets/common.dart';

/// Owner's list of upcoming/past appointments (v1.1 §3.2 / §3.3).
class MyAppointmentsScreen extends StatelessWidget {
  const MyAppointmentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final db = context.read<FirestoreService>();
    final uid = context.watch<AuthController>().user?.uid;
    return Scaffold(
      appBar: AppBar(title: Text(L.of(context).t('appt.title'))),
      body: uid == null
          ? const LoadingView()
          : StreamBuilder<List<Appointment>>(
              stream: db.streamAppointmentsForOwner(uid),
              builder: (context, snap) {
                if (snap.hasError) return ErrorView(error: snap.error);
                if (!snap.hasData) return const LoadingView();
                final appts = snap.data!;
                if (appts.isEmpty) {
                  return const EmptyView(
                    icon: Icons.calendar_month,
                    message:
                        'No appointments yet.\nBook one from a pet’s dashboard.',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: appts.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) => Entrance(
                      index: i, child: _AppointmentCard(appt: appts[i])),
                );
              },
            ),
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  final Appointment appt;
  const _AppointmentCard({required this.appt});

  Color _statusColor(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    switch (appt.status) {
      case 'Confirmed':
        return scheme.primary;
      case 'Completed':
        return context.accents.success;
      case 'Cancelled':
        return scheme.error;
      default:
        return scheme.onSurfaceVariant; // Requested
    }
  }

  IconData get _statusIcon {
    switch (appt.status) {
      case 'Confirmed':
        return Icons.check_circle_outline;
      case 'Completed':
        return Icons.task_alt;
      case 'Cancelled':
        return Icons.cancel_outlined;
      default:
        return Icons.hourglass_top_rounded; // Requested
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final statusColor = _statusColor(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconBubble(
                  icon: appt.isTeleconsult
                      ? Icons.videocam_outlined
                      : Icons.local_hospital_outlined,
                  color: scheme.primary,
                  size: 40,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    appt.isTeleconsult ? 'Video consultation' : 'In-clinic visit',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                StatusPill(
                  label: appt.status,
                  color: statusColor,
                  icon: _statusIcon,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.schedule_rounded,
                    size: 15, color: scheme.onSurfaceVariant),
                const SizedBox(width: 6),
                Text(
                  fmtDateTime(appt.requestedSlot),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            if (appt.reason.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(appt.reason,
                  style: TextStyle(color: scheme.onSurfaceVariant)),
            ],
            if (appt.isTeleconsult && !appt.isCancelled)
              _TeleconsultSection(appt: appt),
            if (appt.isUpcoming) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => _confirmCancel(context),
                  child: Text('Cancel',
                      style: TextStyle(color: scheme.error)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _confirmCancel(BuildContext context) async {
    final db = context.read<FirestoreService>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Cancel appointment?'),
        content: const Text('This will notify your clinic.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Keep')),
          FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Cancel it')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await db.cancelAppointment(appt.appointmentId);
    } catch (e) {
      if (context.mounted) showSnack(context, 'Could not cancel: $e');
    }
  }
}

/// The join link + post-call summary for a teleconsult appointment.
class _TeleconsultSection extends StatelessWidget {
  final Appointment appt;
  const _TeleconsultSection({required this.appt});

  bool get _joinWindowOpen {
    final slot = appt.requestedSlot;
    if (slot == null) return true;
    return DateTime.now().isAfter(slot.subtract(const Duration(minutes: 10)));
  }

  Future<void> _join(BuildContext context, String link) async {
    final analytics = context.read<AnalyticsService>();
    final uri = Uri.tryParse(link);
    if (uri == null) return;
    await analytics.log(AnalyticsEvents.teleconsultLinkOpened);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (context.mounted) showSnack(context, 'Could not open the meeting link');
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = context.read<FirestoreService>();
    final scheme = Theme.of(context).colorScheme;
    return StreamBuilder<Teleconsultation?>(
      stream: db.streamTeleconsult(appt.appointmentId),
      builder: (context, snap) {
        final tc = snap.data;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 12),
            if (tc != null && tc.hasLink) ...[
              FilledButton.icon(
                onPressed: _joinWindowOpen
                    ? () => _join(context, tc.meetingLink)
                    : null,
                icon: const Icon(Icons.video_call_outlined),
                label: Text(_joinWindowOpen
                    ? 'Join on Google Meet / Zoom'
                    : 'Join opens 10 min before'),
              ),
            ] else if (appt.isConfirmed) ...[
              Text('Your clinic will add a meeting link soon.',
                  style: TextStyle(
                      color: scheme.onSurfaceVariant, fontSize: 13)),
            ],
            if (tc != null && tc.hasNotes) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Consultation summary',
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurfaceVariant,
                            fontSize: 12)),
                    const SizedBox(height: 4),
                    Text(tc.notes),
                    if (tc.followUpRequired) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.info_outline,
                              size: 16, color: scheme.error),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'An in-person visit is recommended.',
                              style: TextStyle(
                                  color: scheme.error, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
