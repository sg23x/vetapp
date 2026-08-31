import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/converters.dart';

/// dewormings collection (spec 4).
class Deworming {
  final String dewormingId;
  final String petId;
  final DateTime? dateGiven;
  final DateTime? nextDueDate;
  final String? vetId;
  final String source; // 'vet' | 'owner'
  final bool verified;
  final String? clinicId;

  const Deworming({
    required this.dewormingId,
    required this.petId,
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

  factory Deworming.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Deworming(
      dewormingId: doc.id,
      petId: d['petId'] ?? '',
      dateGiven: tsToDate(d['dateGiven']),
      nextDueDate: tsToDate(d['nextDueDate']),
      vetId: d['vetId'],
      source: d['source'] ?? 'vet',
      verified: d['verified'] ?? true,
      clinicId: d['clinicId'],
    );
  }

  Map<String, dynamic> toMap() => {
        'petId': petId,
        'dateGiven': dateToTs(dateGiven),
        'nextDueDate': dateToTs(nextDueDate),
        'vetId': vetId,
        'source': source,
        'verified': verified,
        'clinicId': clinicId,
      };
}
