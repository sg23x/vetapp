import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/analytics_events.dart';
import '../../core/models/appointment.dart';
import '../../core/models/vet.dart';
import '../../core/routing/routes.dart';
import '../../core/services/analytics_service.dart';
import '../../core/services/firestore_service.dart';
import '../../core/state/auth_controller.dart';
import '../../core/utils/date_format.dart';
import '../../shared/widgets/common.dart';

/// Owner books an in-clinic visit or a video consultation (v1.1 §3.1).
/// Slots come from fixed clinic hours rather than a generic scheduler (§5.1).
class BookAppointmentScreen extends StatefulWidget {
  final String petId;
  const BookAppointmentScreen({super.key, required this.petId});
  @override
  State<BookAppointmentScreen> createState() => _BookAppointmentScreenState();
}

class _BookAppointmentScreenState extends State<BookAppointmentScreen> {
  final _reason = TextEditingController();
  String _type = Appointment.typeInPerson;
  DateTime _day = _dateOnly(DateTime.now());
  DateTime? _slot;
  List<Vet> _vets = const [];
  String? _vetId;
  bool _loading = true;
  bool _saving = false;

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  // Clinic hours: two blocks, 30-minute slots.
  static const _blocks = [
    (startHour: 9, endHour: 11),
    (startHour: 16, endHour: 18),
  ];

  @override
  void initState() {
    super.initState();
    _loadVets();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _loadVets() async {
    final db = context.read<FirestoreService>();
    try {
      _vets = await db.getVets();
      if (_vets.length == 1) _vetId = _vets.first.vetId;
    } catch (_) {/* vet selection is optional */}
    if (mounted) setState(() => _loading = false);
  }

  List<DateTime> _slotsFor(DateTime day) {
    final now = DateTime.now();
    final slots = <DateTime>[];
    for (final b in _blocks) {
      for (var h = b.startHour; h < b.endHour; h++) {
        for (final m in [0, 30]) {
          final s = DateTime(day.year, day.month, day.day, h, m);
          if (s.isAfter(now)) slots.add(s);
        }
      }
    }
    return slots;
  }

  Future<void> _book() async {
    if (_slot == null) {
      showSnack(context, 'Pick a time slot');
      return;
    }
    final db = context.read<FirestoreService>();
    final analytics = context.read<AnalyticsService>();
    final ownerId = context.read<AuthController>().user!.uid;
    setState(() => _saving = true);
    try {
      await db.createAppointment(
        petId: widget.petId,
        ownerId: ownerId,
        type: _type,
        requestedSlot: _slot!,
        vetId: _vetId,
        reason: _reason.text.trim(),
      );
      await analytics.log(AnalyticsEvents.appointmentRequested);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showSnack(context, 'Could not book: $e');
      return;
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Request sent'),
        content: const Text(
            'Your clinic will confirm the appointment shortly. You’ll see it '
            'under My Appointments.'),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (mounted) popOrGo(context, Routes.appointments);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: LoadingView());
    }
    final slots = _slotsFor(_day);
    final days = List.generate(14, (i) => _dateOnly(DateTime.now()).add(Duration(days: i)));
    return Scaffold(
      appBar: AppBar(title: const Text('Book Appointment')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Type', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                    value: Appointment.typeInPerson,
                    icon: Icon(Icons.local_hospital_outlined),
                    label: Text('In-clinic')),
                ButtonSegment(
                    value: Appointment.typeTeleconsult,
                    icon: Icon(Icons.videocam_outlined),
                    label: Text('Video')),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            ),
            if (_vets.length > 1) ...[
              const SizedBox(height: 20),
              Text('Vet', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _vetId,
                decoration: const InputDecoration(labelText: 'Choose a vet'),
                items: _vets
                    .map((v) =>
                        DropdownMenuItem(value: v.vetId, child: Text(v.name)))
                    .toList(),
                onChanged: (v) => setState(() => _vetId = v),
              ),
            ],
            const SizedBox(height: 20),
            Text('Day', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            SizedBox(
              height: 76,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: days.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final d = days[i];
                  final selected = d == _day;
                  return _DayChip(
                    day: d,
                    selected: selected,
                    onTap: () => setState(() {
                      _day = d;
                      _slot = null;
                    }),
                  );
                },
              ),
            ),
            const SizedBox(height: 20),
            Text('Time', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            if (slots.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('No slots left today — pick another day.',
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant)),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in slots)
                    ChoiceChip(
                      label: Text(fmtTime(s)),
                      selected: _slot == s,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _slot = s),
                    ),
                ],
              ),
            const SizedBox(height: 20),
            TextField(
              controller: _reason,
              minLines: 2,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Reason (optional)',
                hintText: 'e.g. limping on left front leg',
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _book,
              child: _saving
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Request appointment'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  final DateTime day;
  final bool selected;
  final VoidCallback onTap;
  const _DayChip(
      {required this.day, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final isLight = Theme.of(context).brightness == Brightness.light;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        width: 62,
        decoration: BoxDecoration(
          color: selected
              ? scheme.primary
              : (isLight
                  ? scheme.surfaceContainerLowest
                  : scheme.surfaceContainerLow),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? scheme.primary
                : scheme.outlineVariant.withValues(alpha: 0.8),
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: scheme.primary.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(weekdays[day.weekday - 1],
                style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    color: selected
                        ? scheme.onPrimary.withValues(alpha: 0.85)
                        : scheme.onSurfaceVariant)),
            const SizedBox(height: 4),
            Text('${day.day}',
                style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: selected ? scheme.onPrimary : scheme.onSurface)),
          ],
        ),
      ),
    );
  }
}
