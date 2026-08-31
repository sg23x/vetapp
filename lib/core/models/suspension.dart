import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/converters.dart';

/// suspensions/{uid} — an admin-applied block on an account.
///
/// Presence of the doc blocks that user's writes everywhere (enforced in
/// firestore.rules, not just the UI). [until] null means indefinite; a past
/// [until] means the suspension has lapsed and no longer blocks, so the doc can
/// linger harmlessly until an admin clears it.
class Suspension {
  final String uid;
  final String reason;
  final DateTime? until;
  final String byUid;
  final String byName;
  final DateTime? at;

  const Suspension({
    required this.uid,
    this.reason = '',
    this.until,
    this.byUid = '',
    this.byName = '',
    this.at,
  });

  /// False once [until] has passed — matches the rule, so the UI never claims
  /// an account is blocked when the server would let it write.
  bool get isActive => until == null || DateTime.now().isBefore(until!);

  bool get isIndefinite => until == null;

  factory Suspension.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Suspension(
      uid: doc.id,
      reason: d['reason'] ?? '',
      until: tsToDate(d['until']),
      byUid: d['byUid'] ?? '',
      byName: d['byName'] ?? '',
      at: tsToDate(d['at']),
    );
  }
}

/// One row of the admin's account list: an owner or staff member plus whatever
/// suspension currently applies to them.
class ManagedAccount {
  final String uid;
  final String name;
  final String contact; // phone for owners, email for staff
  final String role; // 'owner' | 'staff'
  final Suspension? suspension;

  const ManagedAccount({
    required this.uid,
    required this.name,
    required this.contact,
    required this.role,
    this.suspension,
  });

  bool get isBlocked => suspension?.isActive ?? false;
  bool get isStaff => role == 'staff';

  String get displayName =>
      name.trim().isNotEmpty ? name.trim() : (contact.isNotEmpty ? contact : uid);
}
