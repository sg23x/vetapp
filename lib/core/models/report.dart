import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/converters.dart';

/// reports collection (spec 4). Uploaded by clinic ("vet") or owner ("owner").
class Report {
  final String reportId;
  final String petId;
  final String fileUrl;
  final String type; // Bloodwork / X-ray / Other
  final String uploadedBy; // "owner" or "vet"
  final DateTime? date;
  final String? note; // optional, e.g. "From Dr. X, 2024" (owner uploads)
  final String? clinicId;

  const Report({
    required this.reportId,
    required this.petId,
    required this.fileUrl,
    this.type = 'Other',
    this.uploadedBy = 'owner',
    this.date,
    this.note,
    this.clinicId,
  });

  bool get isPdf => fileUrl.toLowerCase().contains('.pdf');

  factory Report.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Report(
      reportId: doc.id,
      petId: d['petId'] ?? '',
      fileUrl: d['fileUrl'] ?? '',
      type: d['type'] ?? 'Other',
      uploadedBy: d['uploadedBy'] ?? 'owner',
      date: tsToDate(d['date']),
      note: d['note'],
      clinicId: d['clinicId'],
    );
  }

  Map<String, dynamic> toMap() => {
        'petId': petId,
        'fileUrl': fileUrl,
        'type': type,
        'uploadedBy': uploadedBy,
        'date': dateToTs(date),
        'note': note,
        'clinicId': clinicId,
      };
}
