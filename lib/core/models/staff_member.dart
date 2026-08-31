import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/converters.dart';

/// staff/{uid} — one person working at a clinic.
///
/// [clinicRole] splits a clinic internally: the vet who registered the clinic
/// runs it, everyone who joins with the invite code answers to them. Records
/// created before roles existed have no field and are treated as clinic admins,
/// so nobody is locked out of their own clinic by the upgrade.
class StaffMember {
  final String uid;
  final String name;
  final String email;
  final String? clinicId;
  final String clinicRole; // 'clinicAdmin' | 'receptionist'
  final DateTime? createdAt;

  const StaffMember({
    required this.uid,
    this.name = '',
    this.email = '',
    this.clinicId,
    this.clinicRole = 'clinicAdmin',
    this.createdAt,
  });

  static const roleAdmin = 'clinicAdmin';
  static const roleReceptionist = 'receptionist';

  bool get isClinicAdmin => clinicRole != roleReceptionist;
  String get roleLabel => isClinicAdmin ? 'Clinic admin' : 'Receptionist';
  String get displayName => name.trim().isNotEmpty ? name.trim() : email;

  factory StaffMember.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return StaffMember(
      uid: doc.id,
      name: d['name'] ?? '',
      email: d['email'] ?? '',
      clinicId: d['clinicId'],
      clinicRole: d['clinicRole'] ?? roleAdmin,
      createdAt: tsToDate(d['createdAt']),
    );
  }
}

/// feedback/{id} — an in-app bug report or idea, from an owner or clinic staff.
class FeedbackReport {
  final String id;
  final String actorUid;
  final String actorRole;
  final String actorName;
  final String? clinicId;
  final String kind; // 'Bug' | 'Idea' | 'Other'
  final String message;
  final String screen;
  final String status; // 'Open' | 'Done'
  final DateTime? at;

  const FeedbackReport({
    required this.id,
    this.actorUid = '',
    this.actorRole = 'owner',
    this.actorName = '',
    this.clinicId,
    this.kind = 'Other',
    this.message = '',
    this.screen = '',
    this.status = 'Open',
    this.at,
  });

  static const kinds = ['Bug', 'Idea', 'Other'];

  bool get isOpen => status == 'Open';
  bool get isBug => kind == 'Bug';
  String get actorLabel =>
      actorName.trim().isNotEmpty ? actorName.trim() : actorUid;

  factory FeedbackReport.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return FeedbackReport(
      id: doc.id,
      actorUid: d['actorUid'] ?? '',
      actorRole: d['actorRole'] ?? 'owner',
      actorName: d['actorName'] ?? '',
      clinicId: d['clinicId'],
      kind: d['kind'] ?? 'Other',
      message: d['message'] ?? '',
      screen: d['screen'] ?? '',
      status: d['status'] ?? 'Open',
      at: tsToDate(d['at']),
    );
  }
}
