import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/converters.dart';

/// visits collection (spec 4).
class Visit {
  final String visitId;
  final String petId;
  final DateTime? date;
  final String complaint;
  final String diagnosis;
  final String treatment;
  final String? vetId;
  final DateTime? nextVisitRecommended; // drives the visit reminder (v1.1)
  final String? clinicId;
  final DateTime? createdAt;

  const Visit({
    required this.visitId,
    required this.petId,
    this.date,
    this.complaint = '',
    this.diagnosis = '',
    this.treatment = '',
    this.vetId,
    this.nextVisitRecommended,
    this.createdAt,
    this.clinicId,
  });

  factory Visit.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Visit(
      visitId: doc.id,
      petId: d['petId'] ?? '',
      date: tsToDate(d['date']),
      complaint: d['complaint'] ?? '',
      diagnosis: d['diagnosis'] ?? '',
      treatment: d['treatment'] ?? '',
      vetId: d['vetId'],
      nextVisitRecommended: tsToDate(d['nextVisitRecommended']),
      createdAt: tsToDate(d['createdAt']),
      clinicId: d['clinicId'],
    );
  }

  Map<String, dynamic> toMap() => {
        'petId': petId,
        'date': dateToTs(date),
        'complaint': complaint,
        'diagnosis': diagnosis,
        'treatment': treatment,
        'vetId': vetId,
        'nextVisitRecommended': dateToTs(nextVisitRecommended),
        'clinicId': clinicId,
        'createdAt': dateToTs(createdAt),
      };
}
