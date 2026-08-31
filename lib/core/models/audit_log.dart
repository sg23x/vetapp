import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/converters.dart';

/// auditLogs collection — an append-only trail of every record the app writes,
/// from both the owner app and the vet panel.
///
/// Entries are written client-side by [FirestoreService] alongside the write
/// they describe, and are immutable once written (rules forbid update/delete).
/// Readable only by an admin. Pet and actor names are denormalized in so the
/// trail stays readable without granting an admin access to the records
/// themselves — and so it still reads correctly if a record is later renamed.
class AuditLog {
  final String logId;
  final DateTime? at;
  final String actorUid;
  final String actorRole; // 'owner' | 'staff' | 'admin'
  final String actorName;
  final String action; // 'create' | 'update' | 'delete'
  final String collection; // e.g. 'vaccinations'
  final String docId;
  final String? petId;
  final String? petName;
  final String summary; // human-readable, e.g. 'Added Rabies vaccination'
  final Map<String, dynamic> details;

  const AuditLog({
    required this.logId,
    this.at,
    this.actorUid = '',
    this.actorRole = 'owner',
    this.actorName = '',
    this.action = 'create',
    this.collection = '',
    this.docId = '',
    this.petId,
    this.petName,
    this.summary = '',
    this.details = const {},
  });

  static const actionCreate = 'create';
  static const actionUpdate = 'update';
  static const actionDelete = 'delete';

  bool get byStaff => actorRole == 'staff';
  bool get byOwner => actorRole == 'owner';
  bool get byAdmin => actorRole == 'admin';

  /// Falls back to the raw uid so an entry written before a profile existed is
  /// still attributable.
  String get actorLabel =>
      actorName.trim().isNotEmpty ? actorName.trim() : actorUid;

  factory AuditLog.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return AuditLog(
      logId: doc.id,
      at: tsToDate(d['at']),
      actorUid: d['actorUid'] ?? '',
      actorRole: d['actorRole'] ?? 'owner',
      actorName: d['actorName'] ?? '',
      action: d['action'] ?? actionCreate,
      collection: d['collection'] ?? '',
      docId: d['docId'] ?? '',
      petId: d['petId'],
      petName: d['petName'],
      summary: d['summary'] ?? '',
      details: Map<String, dynamic>.from(d['details'] as Map? ?? const {}),
    );
  }
}
