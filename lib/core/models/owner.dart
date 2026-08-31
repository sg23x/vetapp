import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/converters.dart';

/// owners collection (spec 4). Doc ID = Firebase Auth UID.
class Owner {
  final String ownerId;
  final String name;
  final String phone;
  final String area;
  final DateTime? consentGivenAt;
  final String? fcmToken;
  /// Clinics this owner is a patient of — drives which staff may read them.
  final List<String> clinicIds;
  final DateTime? createdAt;

  const Owner({
    required this.ownerId,
    required this.name,
    required this.phone,
    required this.area,
    this.consentGivenAt,
    this.fcmToken,
    this.clinicIds = const [],
    this.createdAt,
  });

  bool get hasConsented => consentGivenAt != null;

  factory Owner.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Owner(
      ownerId: doc.id,
      name: d['name'] ?? '',
      phone: d['phone'] ?? '',
      area: d['area'] ?? '',
      consentGivenAt: tsToDate(d['consentGivenAt']),
      fcmToken: d['fcmToken'],
      clinicIds:
          List<String>.from((d['clinicIds'] as List<dynamic>?) ?? const []),
      createdAt: tsToDate(d['createdAt']),
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'phone': phone,
        'area': area,
        'consentGivenAt': dateToTs(consentGivenAt),
        'fcmToken': fcmToken,
        'clinicIds': clinicIds,
        'createdAt': dateToTs(createdAt),
      };

  Owner copyWith({
    String? name,
    String? area,
    DateTime? consentGivenAt,
    String? fcmToken,
  }) =>
      Owner(
        ownerId: ownerId,
        name: name ?? this.name,
        phone: phone,
        area: area ?? this.area,
        consentGivenAt: consentGivenAt ?? this.consentGivenAt,
        fcmToken: fcmToken ?? this.fcmToken,
        clinicIds: clinicIds,
        createdAt: createdAt,
      );
}
