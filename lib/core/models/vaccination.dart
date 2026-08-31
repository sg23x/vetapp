import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/converters.dart';

/// vaccinations collection (spec 4).
class Vaccination {
  final String vaccinationId;
  final String petId;
  final String vaccineType;
  final DateTime? dateGiven;
  final DateTime? nextDueDate;
  final String? vetId;
  final String source; // 'vet' | 'owner'
  final bool verified; // authoritative for Pet ID + reminders only when true
  final String? clinicId;

  const Vaccination({
    required this.vaccinationId,
    required this.petId,
    required this.vaccineType,
    this.dateGiven,
    this.nextDueDate,
    this.vetId,
    this.source = 'vet',
    this.verified = true,
    this.clinicId,
  });

  bool get isOwnerReported => source == 'owner';

  bool get isOverdue =>
      nextDueDate != null && nextDueDate!.isBefore(DateTime.now());

  factory Vaccination.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Vaccination(
      vaccinationId: doc.id,
      petId: d['petId'] ?? '',
      vaccineType: d['vaccineType'] ?? '',
      dateGiven: tsToDate(d['dateGiven']),
      nextDueDate: tsToDate(d['nextDueDate']),
      vetId: d['vetId'],
      // Legacy records (pre-v1.1) were clinic-entered → authoritative.
      source: d['source'] ?? 'vet',
      verified: d['verified'] ?? true,
      clinicId: d['clinicId'],
    );
  }

  Map<String, dynamic> toMap() => {
        'petId': petId,
        'vaccineType': vaccineType,
        'dateGiven': dateToTs(dateGiven),
        'nextDueDate': dateToTs(nextDueDate),
        'vetId': vetId,
        'source': source,
        'verified': verified,
        'clinicId': clinicId,
      };
}
