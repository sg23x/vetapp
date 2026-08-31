import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/converters.dart';
import 'weight_entry.dart';

/// pets collection (spec 4).
class Pet {
  final String petId;
  final String ownerId;
  final String name;
  final String species; // Dog / Cat / Other
  final String breed;
  final String sex; // Male / Female
  final DateTime? dob;
  final String? photoUrl;
  final String? microchipNumber;
  final String? rabiesTagNumber;
  final String? shareId; // token for public Pet ID link / QR
  final String? clinicId; // the clinic this pet is a patient of
  final List<WeightEntry> weightLog;
  final DateTime? createdAt;

  const Pet({
    required this.petId,
    required this.ownerId,
    required this.name,
    required this.species,
    this.breed = '',
    this.sex = '',
    this.dob,
    this.photoUrl,
    this.microchipNumber,
    this.rabiesTagNumber,
    this.shareId,
    this.clinicId,
    this.weightLog = const [],
    this.createdAt,
  });

  factory Pet.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Pet(
      petId: doc.id,
      ownerId: d['ownerId'] ?? '',
      name: d['name'] ?? '',
      species: d['species'] ?? 'Other',
      breed: d['breed'] ?? '',
      sex: d['sex'] ?? '',
      dob: tsToDate(d['dob']),
      photoUrl: d['photoUrl'],
      microchipNumber: d['microchipNumber'],
      rabiesTagNumber: d['rabiesTagNumber'],
      shareId: d['shareId'],
      clinicId: d['clinicId'],
      weightLog: ((d['weightLog'] as List<dynamic>?) ?? [])
          .map((e) => WeightEntry.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      createdAt: tsToDate(d['createdAt']),
    );
  }

  Map<String, dynamic> toMap() => {
        'ownerId': ownerId,
        'name': name,
        'species': species,
        'breed': breed,
        'sex': sex,
        'dob': dateToTs(dob),
        'photoUrl': photoUrl,
        'microchipNumber': microchipNumber,
        'rabiesTagNumber': rabiesTagNumber,
        'shareId': shareId,
        'clinicId': clinicId,
        'weightLog': weightLog.map((e) => e.toMap()).toList(),
        'createdAt': dateToTs(createdAt),
      };

  int? get ageInMonths {
    if (dob == null) return null;
    final now = DateTime.now();
    var months = (now.year - dob!.year) * 12 + (now.month - dob!.month);
    if (now.day < dob!.day) months -= 1;
    return months < 0 ? 0 : months;
  }

  String get ageLabel {
    final m = ageInMonths;
    if (m == null) return 'Age unknown';
    if (m < 12) return '$m mo';
    final years = m ~/ 12;
    final months = m % 12;
    return months == 0 ? '$years yr' : '$years yr $months mo';
  }

  Pet copyWith({
    String? name,
    String? species,
    String? breed,
    String? sex,
    DateTime? dob,
    String? photoUrl,
    String? microchipNumber,
    String? rabiesTagNumber,
    String? shareId,
    String? clinicId,
    List<WeightEntry>? weightLog,
  }) =>
      Pet(
        petId: petId,
        ownerId: ownerId,
        name: name ?? this.name,
        species: species ?? this.species,
        breed: breed ?? this.breed,
        sex: sex ?? this.sex,
        dob: dob ?? this.dob,
        photoUrl: photoUrl ?? this.photoUrl,
        microchipNumber: microchipNumber ?? this.microchipNumber,
        rabiesTagNumber: rabiesTagNumber ?? this.rabiesTagNumber,
        shareId: shareId ?? this.shareId,
        clinicId: clinicId ?? this.clinicId,
        weightLog: weightLog ?? this.weightLog,
        createdAt: createdAt,
      );
}
