import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/converters.dart';

/// teleconsultations collection (v1.1). The call happens on Google Meet / Zoom
/// outside the app; this record just holds the link and the vet's post-call
/// notes. Keyed 1:1 by its appointmentId for simple lookups.
class Teleconsultation {
  final String teleconsultId;
  final String appointmentId;
  final String meetingLink;
  final String notes;
  final bool followUpRequired;
  final DateTime? completedAt;

  const Teleconsultation({
    required this.teleconsultId,
    required this.appointmentId,
    this.meetingLink = '',
    this.notes = '',
    this.followUpRequired = false,
    this.completedAt,
  });

  bool get hasLink => meetingLink.trim().isNotEmpty;
  bool get hasNotes => notes.trim().isNotEmpty;

  factory Teleconsultation.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Teleconsultation(
      teleconsultId: doc.id,
      appointmentId: d['appointmentId'] ?? '',
      meetingLink: d['meetingLink'] ?? '',
      notes: d['notes'] ?? '',
      followUpRequired: d['followUpRequired'] ?? false,
      completedAt: tsToDate(d['completedAt']),
    );
  }
}
