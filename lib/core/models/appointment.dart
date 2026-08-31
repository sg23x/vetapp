import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/converters.dart';

/// appointments collection (v1.1) — single-clinic booking.
class Appointment {
  final String appointmentId;
  final String petId;
  final String ownerId;
  final String? vetId;
  final String type; // 'In-person' | 'Teleconsult'
  final DateTime? requestedSlot;
  final String status; // Requested | Confirmed | Completed | Cancelled
  final String reason;
  final String? clinicId;
  final DateTime? createdAt;

  const Appointment({
    required this.appointmentId,
    required this.petId,
    required this.ownerId,
    this.vetId,
    this.type = 'In-person',
    this.requestedSlot,
    this.status = 'Requested',
    this.reason = '',
    this.createdAt,
    this.clinicId,
  });

  static const typeInPerson = 'In-person';
  static const typeTeleconsult = 'Teleconsult';

  bool get isTeleconsult => type == typeTeleconsult;
  bool get isCancelled => status == 'Cancelled';
  bool get isCompleted => status == 'Completed';
  bool get isConfirmed => status == 'Confirmed';
  bool get isUpcoming => status == 'Requested' || status == 'Confirmed';

  factory Appointment.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Appointment(
      appointmentId: doc.id,
      petId: d['petId'] ?? '',
      ownerId: d['ownerId'] ?? '',
      vetId: d['vetId'],
      type: d['type'] ?? typeInPerson,
      requestedSlot: tsToDate(d['requestedSlot']),
      status: d['status'] ?? 'Requested',
      reason: d['reason'] ?? '',
      createdAt: tsToDate(d['createdAt']),
      clinicId: d['clinicId'],
    );
  }

  Map<String, dynamic> toMap() => {
        'petId': petId,
        'ownerId': ownerId,
        'vetId': vetId,
        'type': type,
        'requestedSlot': dateToTs(requestedSlot),
        'status': status,
        'reason': reason,
        'clinicId': clinicId,
        'createdAt': dateToTs(createdAt),
      };
}
