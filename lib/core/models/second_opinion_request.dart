import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/converters.dart';

/// secondOpinionRequests collection (v1.1). An advisory expert review of an
/// uploaded report — additional professional opinion, never a replacement for
/// the original diagnosis.
class SecondOpinionRequest {
  final String requestId;
  final String petId;
  final String ownerId;
  final String reportId;
  final String status; // Requested | In Review | Completed
  final String opinionText;
  final String? reviewingVetId;
  final DateTime? requestedAt;
  final DateTime? completedAt;
  final num? feeAmount;

  const SecondOpinionRequest({
    required this.requestId,
    required this.petId,
    required this.ownerId,
    required this.reportId,
    this.status = 'Requested',
    this.opinionText = '',
    this.reviewingVetId,
    this.requestedAt,
    this.completedAt,
    this.feeAmount,
  });

  static const statusRequested = 'Requested';
  static const statusInReview = 'In Review';
  static const statusCompleted = 'Completed';

  bool get isCompleted => status == statusCompleted;

  factory SecondOpinionRequest.fromDoc(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return SecondOpinionRequest(
      requestId: doc.id,
      petId: d['petId'] ?? '',
      ownerId: d['ownerId'] ?? '',
      reportId: d['reportId'] ?? '',
      status: d['status'] ?? statusRequested,
      opinionText: d['opinionText'] ?? '',
      reviewingVetId: d['reviewingVetId'],
      requestedAt: tsToDate(d['requestedAt']),
      completedAt: tsToDate(d['completedAt']),
      feeAmount: d['feeAmount'] as num?,
    );
  }
}
