import 'package:cloud_firestore/cloud_firestore.dart';

/// clinics collection (spec 4).
class Clinic {
  final String clinicId;
  final String name;
  final String address;
  final String phone;

  const Clinic({
    required this.clinicId,
    required this.name,
    this.address = '',
    this.phone = '',
  });

  factory Clinic.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Clinic(
      clinicId: doc.id,
      name: d['name'] ?? '',
      address: d['address'] ?? '',
      phone: d['phone'] ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'address': address,
        'phone': phone,
      };
}
