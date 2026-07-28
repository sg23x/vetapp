import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/analytics_events.dart';
import '../../core/models/appointment.dart';
import '../../core/routing/routes.dart';
import '../../core/services/analytics_service.dart';
import '../../core/services/firestore_service.dart';
import '../../core/utils/date_format.dart';
import '../../shared/widgets/common.dart';

/// Staff view of one appointment (v1.1 §4.2): confirm/cancel, paste the
/// Meet/Zoom link, and add post-call notes.
class VetAppointmentDetailScreen extends StatefulWidget {
  final String appointmentId;
  const VetAppointmentDetailScreen({super.key, required this.appointmentId});
  @override
  State<VetAppointmentDetailScreen> createState() =>
      _VetAppointmentDetailScreenState();
}

class _VetAppointmentDetailScreenState
    extends State<VetAppointmentDetailScreen> {
  final _link = TextEditingController();
  final _notes = TextEditingController();
  bool _followUp = false;
  Appointment? _appt;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _link.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final db = context.read<FirestoreService>();
    try {
      final appt = await db.getAppointment(widget.appointmentId);
      final tc = await db.getTeleconsult(widget.appointmentId);
      if (tc != null) {
        _link.text = tc.meetingLink;
        _notes.text = tc.notes;
        _followUp = tc.followUpRequired;
      }
      if (mounted) {
        setState(() {
          _appt = appt;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        showSnack(context, 'Could not load: $e');
      }
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      await _load();
    } catch (e) {
      if (mounted) showSnack(context, 'Failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: LoadingView());
    final appt = _appt;
    if (appt == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyView(
            icon: Icons.calendar_month,
            message: 'This appointment no longer exists.'),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Appointment')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              IconBubble(
                icon: appt.isTeleconsult
                    ? Icons.videocam_outlined
                    : Icons.local_hospital_outlined,
                color: scheme.primary,
                size: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  appt.isTeleconsult
                      ? 'Video consultation'
                      : 'In-clinic visit',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          InfoRow(label: 'When', value: fmtDateTime(appt.requestedSlot)),
          InfoRow(label: 'Status', value: appt.status),
          if (appt.reason.isNotEmpty)
            InfoRow(label: 'Reason', value: appt.reason),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => context.push(Routes.vetPet(appt.petId)),
            icon: const Icon(Icons.pets),
            label: const Text('Open pet record'),
          ),
          const Divider(height: 32),

          // --- status actions ---
          if (appt.status == 'Requested') ...[
            FilledButton.icon(
              onPressed: _busy
                  ? null
                  : () {
                      final db = context.read<FirestoreService>();
                      final analytics = context.read<AnalyticsService>();
                      _run(() async {
                        await db.setAppointmentStatus(
                            appt.appointmentId, 'Confirmed');
                        await analytics
                            .log(AnalyticsEvents.appointmentConfirmed);
                      });
                    },
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Confirm appointment'),
            ),
            const SizedBox(height: 8),
            _cancelButton(appt),
          ],

          if (appt.isConfirmed) ...[
            if (appt.isTeleconsult) _teleconsultConfirmedSection(appt),
            if (!appt.isTeleconsult) ...[
              FilledButton.icon(
                onPressed: _busy
                    ? null
                    : () => _run(() => context
                        .read<FirestoreService>()
                        .setAppointmentStatus(appt.appointmentId, 'Completed')),
                icon: const Icon(Icons.task_alt),
                label: const Text('Mark completed'),
              ),
              const SizedBox(height: 8),
            ],
            _cancelButton(appt),
          ],

          if (appt.isCompleted && appt.isTeleconsult)
            _teleconsultReadOnly(),

          if (appt.isCancelled)
            Text('This appointment was cancelled.',
                style: TextStyle(color: scheme.error)),
        ],
      ),
    );
  }

  Widget _cancelButton(Appointment appt) => TextButton.icon(
        onPressed: _busy
            ? null
            : () => _run(() => context
                .read<FirestoreService>()
                .cancelAppointment(appt.appointmentId)),
        icon: Icon(Icons.cancel_outlined,
            color: Theme.of(context).colorScheme.error),
        label: Text('Cancel appointment',
            style: TextStyle(color: Theme.of(context).colorScheme.error)),
      );

  Widget _teleconsultConfirmedSection(Appointment appt) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Meeting link',
            style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        TextField(
          controller: _link,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            labelText: 'Google Meet / Zoom URL',
            hintText: 'https://meet.google.com/…',
          ),
        ),
        const SizedBox(height: 8),
        FilledButton.tonal(
          onPressed: _busy
              ? null
              : () {
                  final link = _link.text.trim();
                  if (link.isEmpty) {
                    showSnack(context, 'Paste a meeting link first');
                    return;
                  }
                  _run(() => context
                      .read<FirestoreService>()
                      .setTeleconsultLink(appt.appointmentId, link));
                },
          child: const Text('Save link (notifies owner)'),
        ),
        const Divider(height: 32),
        Text('After the call',
            style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        TextField(
          controller: _notes,
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(
            labelText: 'Consultation notes',
            hintText: 'Advice given, observations…',
          ),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('In-person follow-up required'),
          value: _followUp,
          onChanged: (v) => setState(() => _followUp = v ?? false),
        ),
        FilledButton.icon(
          onPressed: _busy
              ? null
              : () {
                  final db = context.read<FirestoreService>();
                  final analytics = context.read<AnalyticsService>();
                  _run(() async {
                    await db.saveTeleconsultNotes(
                      appointmentId: appt.appointmentId,
                      notes: _notes.text.trim(),
                      followUpRequired: _followUp,
                    );
                    await db.setAppointmentStatus(
                        appt.appointmentId, 'Completed');
                    await analytics.log(AnalyticsEvents.teleconsultCompleted);
                  });
                },
          icon: const Icon(Icons.task_alt),
          label: const Text('Save notes & complete'),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _teleconsultReadOnly() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Consultation notes',
            style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 4),
        Text(_notes.text.isEmpty ? '—' : _notes.text),
        if (_followUp) ...[
          const SizedBox(height: 8),
          Text('In-person follow-up was recommended.',
              style:
                  TextStyle(color: Theme.of(context).colorScheme.error)),
        ],
      ],
    );
  }
}
