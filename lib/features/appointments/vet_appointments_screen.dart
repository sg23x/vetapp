import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/models/appointment.dart';
import '../../core/models/teleconsultation.dart';
import '../../core/routing/routes.dart';
import '../../core/services/firestore_service.dart';
import '../../core/utils/date_format.dart';
import '../../shared/widgets/common.dart';

/// Clinic appointments dashboard (v1.1 §4.1). Flags confirmed teleconsults
/// that are still missing a meeting link (§5.2).
class VetAppointmentsScreen extends StatefulWidget {
  const VetAppointmentsScreen({super.key});
  @override
  State<VetAppointmentsScreen> createState() => _VetAppointmentsScreenState();
}

class _VetAppointmentsScreenState extends State<VetAppointmentsScreen> {
  String _typeFilter = 'All'; // All | In-person | Teleconsult
  bool _upcomingOnly = true;

  @override
  Widget build(BuildContext context) {
    final db = context.read<FirestoreService>();
    return Scaffold(
      appBar: AppBar(title: const Text('Appointments')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: Column(
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'All', label: Text('All')),
                    ButtonSegment(
                        value: Appointment.typeInPerson,
                        label: Text('In-clinic')),
                    ButtonSegment(
                        value: Appointment.typeTeleconsult,
                        label: Text('Video')),
                  ],
                  selected: {_typeFilter},
                  onSelectionChanged: (s) =>
                      setState(() => _typeFilter = s.first),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Upcoming only'),
                  value: _upcomingOnly,
                  onChanged: (v) => setState(() => _upcomingOnly = v),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Appointment>>(
              stream: db.streamAllAppointments(),
              builder: (context, snap) {
                if (snap.hasError) return ErrorView(error: snap.error);
                if (!snap.hasData) return const LoadingView();
                var appts = snap.data!;
                if (_typeFilter != 'All') {
                  appts = appts.where((a) => a.type == _typeFilter).toList();
                }
                if (_upcomingOnly) {
                  appts = appts.where((a) => a.isUpcoming).toList();
                }
                // Upcoming ascending (soonest first); otherwise most recent.
                appts.sort((a, b) {
                  final ad = a.requestedSlot ?? DateTime(2100);
                  final bd = b.requestedSlot ?? DateTime(2100);
                  return _upcomingOnly ? ad.compareTo(bd) : bd.compareTo(ad);
                });
                if (appts.isEmpty) {
                  return const EmptyView(
                      icon: Icons.calendar_month,
                      message: 'No appointments here.');
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: appts.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) =>
                      Entrance(index: i, child: _ApptRow(appt: appts[i])),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ApptRow extends StatelessWidget {
  final Appointment appt;
  const _ApptRow({required this.appt});

  @override
  Widget build(BuildContext context) {
    final db = context.read<FirestoreService>();
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: IconBubble(
          icon: appt.isTeleconsult
              ? Icons.videocam_outlined
              : Icons.local_hospital_outlined,
          color: scheme.primary,
          size: 42,
        ),
        title: Text(fmtDateTime(appt.requestedSlot),
            style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(
          '${appt.status}'
          '${appt.reason.isEmpty ? '' : ' · ${appt.reason}'}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: appt.isTeleconsult && appt.isConfirmed
            ? StreamBuilder<Teleconsultation?>(
                stream: db.streamTeleconsult(appt.appointmentId),
                builder: (context, snap) {
                  // A null emission (no teleconsult doc yet) means "no link".
                  // hasData is false on null, so gate on the connection state.
                  final missing =
                      snap.connectionState == ConnectionState.active &&
                          (snap.data == null || !snap.data!.hasLink);
                  if (missing) {
                    return Tooltip(
                      message: 'No meeting link yet',
                      child: StatusPill(
                        label: 'No link',
                        color: scheme.error,
                        icon: Icons.link_off,
                      ),
                    );
                  }
                  return const Icon(Icons.chevron_right);
                },
              )
            : const Icon(Icons.chevron_right),
        onTap: () => context.push(Routes.vetAppointment(appt.appointmentId)),
      ),
    );
  }
}
