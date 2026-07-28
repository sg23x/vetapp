import 'package:cloud_firestore/cloud_firestore.dart';

/// vets collection (spec 4).
class Vet {
  final String vetId;
  final String name;
  final String? clinicId;

  const Vet({
    required this.vetId,
    required this.name,
    this.clinicId,
  });

  factory Vet.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Vet(
      vetId: doc.id,
      name: d['name'] ?? '',
      clinicId: d['clinicId'],
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'clinicId': clinicId,
      };
}
