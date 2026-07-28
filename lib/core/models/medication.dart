import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/converters.dart';

/// medications collection (spec 4).
class Medication {
  final String medicationId;
  final String petId;
  final String drugName;
  final String dose; // free text, e.g. "5mg"
  final String frequency; // Once daily / BID / TID / Weekly / Monthly
  final DateTime? startDate;
  final int? durationDays;
  final DateTime? endDate;
  final DateTime? nextDoseAt; // computed, drives reminders
  final bool active;
  final String? vetId;
  final String? notes;
  final String source; // 'vet' | 'owner'
  final bool verified;

  const Medication({
    required this.medicationId,
    required this.petId,
    required this.drugName,
    this.dose = '',
    this.frequency = 'Once daily',
    this.startDate,
    this.durationDays,
    this.endDate,
    this.nextDoseAt,
    this.active = true,
    this.vetId,
    this.notes,
    this.source = 'vet',
    this.verified = true,
  });

  bool get isOwnerReported => source == 'owner';

  factory Medication.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Medication(
      medicationId: doc.id,
      petId: d['petId'] ?? '',
      drugName: d['drugName'] ?? '',
      dose: d['dose'] ?? '',
      frequency: d['frequency'] ?? 'Once daily',
      startDate: tsToDate(d['startDate']),
      durationDays: (d['durationDays'] as num?)?.toInt(),
      endDate: tsToDate(d['endDate']),
      nextDoseAt: tsToDate(d['nextDoseAt']),
      active: d['active'] ?? true,
      vetId: d['vetId'],
      notes: d['notes'],
      source: d['source'] ?? 'vet',
      verified: d['verified'] ?? true,
    );
  }

  Map<String, dynamic> toMap() => {
        'petId': petId,
        'drugName': drugName,
        'dose': dose,
        'frequency': frequency,
        'startDate': dateToTs(startDate),
        'durationDays': durationDays,
        'endDate': dateToTs(endDate),
        'nextDoseAt': dateToTs(nextDoseAt),
        'active': active,
        'vetId': vetId,
        'notes': notes,
        'source': source,
        'verified': verified,
      };
}
