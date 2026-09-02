import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../utils/converters.dart';
import '../utils/schedule_utils.dart';

/// All Firestore reads/writes. Lists are sorted client-side so the app works
/// before composite indexes are deployed (indexes still ship in
/// firestore.indexes.json for production performance).
class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  CollectionReference<Map<String, dynamic>> get _owners => _db.collection('owners');
  CollectionReference<Map<String, dynamic>> get _pets => _db.collection('pets');
  CollectionReference<Map<String, dynamic>> get _visits => _db.collection('visits');
  CollectionReference<Map<String, dynamic>> get _vaccinations => _db.collection('vaccinations');
  CollectionReference<Map<String, dynamic>> get _dewormings => _db.collection('dewormings');
  CollectionReference<Map<String, dynamic>> get _medications => _db.collection('medications');
  CollectionReference<Map<String, dynamic>> get _reports => _db.collection('reports');
  CollectionReference<Map<String, dynamic>> get _clinics => _db.collection('clinics');
  CollectionReference<Map<String, dynamic>> get _vets => _db.collection('vets');
  CollectionReference<Map<String, dynamic>> get _staff => _db.collection('staff');
  CollectionReference<Map<String, dynamic>> get _publicCards =>
      _db.collection('publicCards');
  CollectionReference<Map<String, dynamic>> get _appointments =>
      _db.collection('appointments');
  CollectionReference<Map<String, dynamic>> get _teleconsults =>
      _db.collection('teleconsultations');
  CollectionReference<Map<String, dynamic>> get _secondOpinions =>
      _db.collection('secondOpinionRequests');
  CollectionReference<Map<String, dynamic>> get _admins => _db.collection('admins');
  CollectionReference<Map<String, dynamic>> get _auditLogs =>
      _db.collection('auditLogs');
  CollectionReference<Map<String, dynamic>> get _suspensions =>
      _db.collection('suspensions');
  CollectionReference<Map<String, dynamic>> get _joinCodes =>
      _db.collection('clinicJoinCodes');
  CollectionReference<Map<String, dynamic>> get _feedback =>
      _db.collection('feedback');

  // ---------------------------------------------------------------- role ----
  Future<bool> isStaff(String uid) async => (await _staff.doc(uid).get()).exists;

  Future<bool> isAdmin(String uid) async => (await _admins.doc(uid).get()).exists;

  /// The caller's own staff record — clinic and in-clinic role. Rules always
  /// permit reading your own entry, so this works during login before any
  /// other permission is established.
  Future<({String? clinicId, String clinicRole})?> getStaffProfile(
      String uid) async {
    final d = await _staff.doc(uid).get();
    if (!d.exists) return null;
    final m = d.data() ?? const {};
    return (
      clinicId: m['clinicId'] as String?,
      // Accounts created before roles existed are their clinic's admin.
      clinicRole: (m['clinicRole'] as String?) ?? 'clinicAdmin',
    );
  }

  // -------------------------------------------------- account suspension ----
  /// The caller's own suspension, if any. Every signed-in user may read their
  /// own doc, so the app can explain a block rather than failing writes
  /// silently. Returns null when the account is in good standing.
  Future<Suspension?> getSuspension(String uid) async {
    try {
      final d = await _suspensions.doc(uid).get();
      if (!d.exists) return null;
      final s = Suspension.fromDoc(d);
      return s.isActive ? s : null; // a lapsed block is not a block
    } catch (_) {
      return null; // never lock someone out because the check itself failed
    }
  }

  Stream<List<Suspension>> streamSuspensions() => _suspensions
      .snapshots()
      .map((s) => s.docs.map(Suspension.fromDoc).toList());

  /// Blocks an account's writes everywhere. [until] null = indefinite.
  /// Admin-only, enforced by rules.
  Future<void> suspendAccount({
    required String uid,
    required String reason,
    DateTime? until,
    required String byUid,
    required String byName,
  }) async {
    await _suspensions.doc(uid).set({
      'reason': reason,
      'until': dateToTs(until),
      'byUid': byUid,
      'byName': byName,
      'at': FieldValue.serverTimestamp(),
    });
    await _audit(
      action: AuditLog.actionUpdate,
      collection: 'suspensions',
      docId: uid,
      summary: until == null
          ? 'Blocked an account indefinitely'
          : 'Blocked an account until ${until.toIso8601String().split('T').first}',
      details: {'reason': reason, 'uid': uid},
    );
  }

  Future<void> liftSuspension(String uid) async {
    await _suspensions.doc(uid).delete();
    await _audit(
      action: AuditLog.actionUpdate,
      collection: 'suspensions',
      docId: uid,
      summary: 'Restored a blocked account',
      details: {'uid': uid},
    );
  }

  // ------------------------------------------------- admin account list ----
  /// Every owner and staff member, for the admin's account console. Owners and
  /// staff are read as two streams and merged, so a change to either refreshes
  /// the list.
  Stream<List<ManagedAccount>> streamManagedAccounts() {
    return _owners.snapshots().asyncMap((ownerSnap) async {
      final staffSnap = await _staff.get();
      final susp = <String, Suspension>{};
      try {
        for (final d in (await _suspensions.get()).docs) {
          susp[d.id] = Suspension.fromDoc(d);
        }
      } catch (_) {
        // Non-fatal: show the roster without block state rather than nothing.
      }
      final rows = <ManagedAccount>[
        for (final d in ownerSnap.docs)
          ManagedAccount(
            uid: d.id,
            name: (d.data()['name'] as String?) ?? '',
            contact: (d.data()['phone'] as String?) ?? '',
            role: 'owner',
            suspension: susp[d.id],
          ),
        for (final d in staffSnap.docs)
          ManagedAccount(
            uid: d.id,
            name: (d.data()['name'] as String?) ?? '',
            contact: (d.data()['email'] as String?) ?? '',
            role: 'staff',
            suspension: susp[d.id],
          ),
      ];
      rows.sort((a, b) {
        if (a.isBlocked != b.isBlocked) return a.isBlocked ? -1 : 1;
        if (a.isStaff != b.isStaff) return a.isStaff ? -1 : 1;
        return a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
      });
      return rows;
    });
  }

  // --------------------------------------------------------------- audit ----
  String? _actorUid;
  String _actorRole = 'owner';
  String _actorName = '';
  /// The signed-in staff member's clinic. Every staff query is scoped to it and
  /// every staff write stamped with it — this is the tenant boundary in the
  /// client, mirroring the one firestore.rules enforces on the server.
  String? _actorClinicId;
  final Map<String, String> _petNameCache = {};
  final Map<String, String?> _petClinicCache = {};

  String? get actorClinicId => _actorClinicId;

  /// An admin has no clinic of their own but may read every clinic's records,
  /// so their queries must NOT carry a clinic filter — otherwise the vet panel
  /// silently returns nothing for them.
  bool get _actorIsAdmin => _actorRole == 'admin';

  /// Identifies who is performing writes so the audit trail can attribute
  /// them. Called by AuthController whenever the signed-in user or its
  /// resolved role changes; clearing it (uid: null) stops audit writes, which
  /// is correct for a signed-out app.
  void setActor({
    String? uid,
    String role = 'owner',
    String name = '',
    String? clinicId,
  }) {
    _actorUid = uid;
    _actorRole = role;
    _actorName = name;
    _actorClinicId = clinicId;
    _petClinicCache.clear();
  }

  /// The clinic a pet belongs to, cached. Owner self-reported entries must be
  /// stamped with it so they land inside the treating clinic's view rather than
  /// floating outside every clinic.
  Future<String?> _petClinic(String petId) async {
    if (_petClinicCache.containsKey(petId)) return _petClinicCache[petId];
    try {
      final c = (await _pets.doc(petId).get()).data()?['clinicId'] as String?;
      _petClinicCache[petId] = c;
      return c;
    } catch (_) {
      return null;
    }
  }

  /// Clinic to stamp on a record: the staff member's own clinic, or for an
  /// owner-written record the clinic their pet belongs to.
  Future<String?> _clinicFor(String petId) async =>
      _actorRole == 'staff' ? _actorClinicId : await _petClinic(petId);

  /// Realtime trail of everything written, newest first. Rules restrict reads
  /// to admins, so this stream errors for anyone else — by design.
  Stream<List<AuditLog>> streamAuditLogs({int limit = 300}) => _auditLogs
      .orderBy('at', descending: true)
      .limit(limit)
      .snapshots()
      .map((s) => s.docs.map(AuditLog.fromDoc).toList());

  /// Pet name for an audit entry, cached — the trail denormalizes it so it
  /// stays readable without granting admins access to the pet records, and so
  /// it still reflects what the pet was called at the time.
  Future<String?> _petName(String petId) async {
    final cached = _petNameCache[petId];
    if (cached != null) return cached;
    try {
      final name = (await _pets.doc(petId).get()).data()?['name'] as String?;
      if (name != null && name.isNotEmpty) _petNameCache[petId] = name;
      return name;
    } catch (_) {
      return null; // best-effort; the entry is still useful without it
    }
  }

  /// Appends one audit entry. Never throws and never rethrows: an audit
  /// failure must not roll back or surface over the write it describes.
  Future<void> _audit({
    required String action,
    required String collection,
    required String docId,
    required String summary,
    String? petId,
    Map<String, dynamic> details = const {},
  }) async {
    final uid = _actorUid;
    if (uid == null) return; // signed out — nothing to attribute
    try {
      await _auditLogs.add({
        'at': FieldValue.serverTimestamp(),
        'actorUid': uid,
        'actorRole': _actorRole,
        'actorName': _actorName,
        'action': action,
        'collection': collection,
        'docId': docId,
        'petId': petId,
        'petName': petId == null ? null : await _petName(petId),
        'summary': summary,
        'details': details,
      });
    } catch (e) {
      debugPrint('audit log failed ($collection/$docId): $e');
    }
  }

  // -------------------------------------------------- clinic registration ----
  /// Creates (or completes) the Firestore side of a clinic account. The three
  /// writes are non-atomic and rule-ordered (staff first, because the clinic
  /// and vet writes require isStaff()), so this is written to be idempotent:
  /// calling it again after an interrupted attempt reuses the existing staff
  /// doc's clinicId and upserts only the missing clinic/vet docs, rather than
  /// leaving a half-registered account. staff updates are denied by rules, so
  /// an existing staff doc is never re-written.
  Future<void> registerClinic({
    required String uid,
    required String email,
    required String vetName,
    required String clinicName,
    String clinicPhone = '',
    String clinicAddress = '',
  }) async {
    final staffDoc = await _staff.doc(uid).get();
    String clinicId;
    if (staffDoc.exists) {
      clinicId = (staffDoc.data()?['clinicId'] as String?) ?? _clinics.doc().id;
    } else {
      clinicId = _clinics.doc().id;
      await _staff.doc(uid).set({
        'role': 'staff',
        // Whoever registers the clinic is its admin; further staff are added
        // by them and default to 'receptionist'.
        'clinicRole': 'clinicAdmin',
        'email': email,
        'name': vetName,
        'clinicId': clinicId,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    await _clinics.doc(clinicId).set({
      'name': clinicName,
      'address': clinicAddress,
      'phone': clinicPhone,
      'createdBy': uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _vets.doc(uid).set({
      'name': vetName,
      'clinicId': clinicId,
    });
    await ensureJoinCode(clinicId);
  }

  // ------------------------------------------------------- clinic team ----
  /// A short, readable invite code for a clinic. Stored keyed BY the code in a
  /// collection no client can read, so possessing the code is the proof.
  static String _newCode() {
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // no I/O/0/1
    final r = Random.secure();
    return List.generate(6, (_) => alphabet[r.nextInt(alphabet.length)]).join();
  }

  /// Returns the clinic's existing invite code, minting one if it has none.
  Future<String> ensureJoinCode(String clinicId) async {
    final clinic = await _clinics.doc(clinicId).get();
    final existing = clinic.data()?['joinCode'] as String?;
    if (existing != null && existing.isNotEmpty) return existing;
    final code = _newCode();
    await _joinCodes.doc(code).set({'clinicId': clinicId});
    await _clinics.doc(clinicId).set({'joinCode': code}, SetOptions(merge: true));
    return code;
  }

  /// Replaces the invite code, invalidating the old one.
  Future<String> rotateJoinCode(String clinicId) async {
    final clinic = await _clinics.doc(clinicId).get();
    final old = clinic.data()?['joinCode'] as String?;
    final code = _newCode();
    await _joinCodes.doc(code).set({'clinicId': clinicId});
    await _clinics.doc(clinicId).set({'joinCode': code}, SetOptions(merge: true));
    if (old != null && old.isNotEmpty) {
      try {
        await _joinCodes.doc(old).delete();
      } catch (_) {
        // Old code already gone; nothing to undo.
      }
    }
    await _audit(
      action: AuditLog.actionUpdate,
      collection: 'clinics',
      docId: clinicId,
      summary: 'Generated a new staff invite code',
    );
    return code;
  }

  /// Joins an existing clinic as a receptionist using its invite code. The
  /// rules verify the code against the unreadable join-code doc, so a wrong
  /// code fails here rather than granting partial access.
  Future<void> joinClinicWithCode({
    required String uid,
    required String email,
    required String name,
    required String clinicId,
    required String joinCode,
  }) async {
    await _staff.doc(uid).set({
      'role': 'staff',
      'clinicRole': 'receptionist',
      'email': email,
      'name': name,
      'clinicId': clinicId,
      'joinCode': joinCode,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _vets.doc(uid).set({'name': name, 'clinicId': clinicId});
  }

  /// Resolves an invite code to its clinic. Clients cannot read the code doc,
  /// so this searches the readable clinic profiles by their published code.
  Future<String?> clinicIdForJoinCode(String code) async {
    final snap =
        await _clinics.where('joinCode', isEqualTo: code).limit(1).get();
    return snap.docs.isEmpty ? null : snap.docs.first.id;
  }

  Stream<List<StaffMember>> streamClinicStaff(String clinicId) => _staff
      .where('clinicId', isEqualTo: clinicId)
      .snapshots()
      .map((s) => s.docs.map(StaffMember.fromDoc).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())));

  Future<void> setStaffRole(String uid, String clinicRole) async {
    await _staff.doc(uid).update({'clinicRole': clinicRole});
    await _audit(
      action: AuditLog.actionUpdate,
      collection: 'staff',
      docId: uid,
      summary: clinicRole == 'clinicAdmin'
          ? 'Made a team member a clinic admin'
          : 'Changed a team member to receptionist',
    );
  }

  Future<void> removeStaff(String uid) async {
    await _staff.doc(uid).delete();
    await _audit(
      action: AuditLog.actionDelete,
      collection: 'staff',
      docId: uid,
      summary: 'Removed a team member from the clinic',
    );
  }

  // ---------------------------------------------------------- feedback ----
  Future<void> submitFeedback({
    required String kind, // 'Bug' | 'Idea' | 'Other'
    required String message,
    String screen = '',
  }) async {
    final uid = _actorUid;
    if (uid == null) return;
    await _feedback.add({
      'actorUid': uid,
      'actorRole': _actorRole,
      'actorName': _actorName,
      'clinicId': _actorClinicId,
      'kind': kind,
      'message': message,
      'screen': screen,
      'status': 'Open',
      'at': FieldValue.serverTimestamp(),
    });
    await _audit(
      action: AuditLog.actionCreate,
      collection: 'feedback',
      docId: 'new',
      summary: 'Sent feedback: $kind',
      details: {'kind': kind},
    );
  }

  Stream<List<FeedbackReport>> streamFeedback() => _feedback
      .orderBy('at', descending: true)
      .limit(300)
      .snapshots()
      .map((s) => s.docs.map(FeedbackReport.fromDoc).toList());

  Future<void> setFeedbackStatus(String id, String status) =>
      _feedback.doc(id).update({'status': status});

  // -------------------------------------------------------------- owners ----
  Future<Owner?> getOwner(String uid) async {
    final doc = await _owners.doc(uid).get();
    return doc.exists ? Owner.fromDoc(doc) : null;
  }

  Stream<Owner?> streamOwner(String uid) =>
      _owners.doc(uid).snapshots().map((d) => d.exists ? Owner.fromDoc(d) : null);

  /// Creates the owner doc on first login if missing (spec 5.1).
  Future<void> ensureOwner(String uid, {required String phone}) async {
    final doc = await _owners.doc(uid).get();
    if (doc.exists) return;
    await _owners.doc(uid).set({
      'name': '',
      'phone': phone,
      'area': '',
      'consentGivenAt': null,
      'fcmToken': null,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> giveConsent(String uid) async {
    await _owners.doc(uid).update({'consentGivenAt': FieldValue.serverTimestamp()});
    await _audit(
      action: AuditLog.actionUpdate,
      collection: 'owners',
      docId: uid,
      summary: 'Accepted the privacy consent',
    );
  }

  Future<void> updateOwnerProfile(String uid, {String? name, String? area}) {
    final data = <String, dynamic>{};
    if (name != null) data['name'] = name;
    if (area != null) data['area'] = area;
    if (data.isEmpty) return Future.value();
    return _owners.doc(uid).update(data).then((_) => _audit(
          action: AuditLog.actionUpdate,
          collection: 'owners',
          docId: uid,
          summary: 'Updated their profile',
          details: data,
        ));
  }

  Future<void> updateFcmToken(String uid, String token) =>
      _owners.doc(uid).update({'fcmToken': token});

  // ---------------------------------------------------------------- pets ----
  Stream<List<Pet>> streamPetsForOwner(String ownerId) => _pets
      .where('ownerId', isEqualTo: ownerId)
      .snapshots()
      .map((s) => s.docs.map(Pet.fromDoc).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())));

  Future<Pet?> getPet(String petId) async {
    final d = await _pets.doc(petId).get();
    return d.exists ? Pet.fromDoc(d) : null;
  }

  Future<List<Pet>> getPetsForOwner(String ownerId) async {
    final snap = await _pets.where('ownerId', isEqualTo: ownerId).get();
    return snap.docs.map(Pet.fromDoc).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  Stream<Pet?> streamPet(String petId) =>
      _pets.doc(petId).snapshots().map((d) => d.exists ? Pet.fromDoc(d) : null);

  Future<String> addPet({
    required String ownerId,
    required String name,
    required String species,
    String breed = '',
    String sex = '',
    DateTime? dob,
    String? photoUrl,
    String? microchipNumber,
    String? rabiesTagNumber,
  }) async {
    // Staff file a pet under their own clinic. An owner adding a pet inherits
    // the clinic they already attend — otherwise the pet (and every
    // appointment booked for it) would be invisible to every clinic, since
    // staff can only see records carrying their own clinicId. An owner with no
    // clinic yet gets null, and the app tells them to ask their clinic to link
    // it (see PetDashboard's unlinked notice).
    final clinic = _actorRole == 'staff'
        ? _actorClinicId
        : await _ownerPrimaryClinic(ownerId);
    final ref = _pets.doc();
    await ref.set({
      'ownerId': ownerId,
      'clinicId': clinic,
      'name': name,
      'species': species,
      'breed': breed,
      'sex': sex,
      'dob': dateToTs(dob),
      'photoUrl': photoUrl,
      'microchipNumber': microchipNumber,
      'rabiesTagNumber': rabiesTagNumber,
      'shareId': _uuid.v4().replaceAll('-', ''),
      'weightLog': <Map<String, dynamic>>[],
      'createdAt': FieldValue.serverTimestamp(),
    });
    if (clinic != null) await _enrolOwner(ownerId, clinic);
    await syncPublicCard(ref.id);
    _petNameCache[ref.id] = name;
    _petClinicCache[ref.id] = clinic;
    await _audit(
      action: AuditLog.actionCreate,
      collection: 'pets',
      docId: ref.id,
      petId: ref.id,
      summary: 'Added $species "$name"',
      details: {'species': species, 'breed': breed},
    );
    return ref.id;
  }

  /// The clinic an owner already attends, if any. Used so a pet they add
  /// themselves lands in that clinic's view rather than nowhere.
  Future<String?> _ownerPrimaryClinic(String ownerId) async {
    try {
      final d = await _owners.doc(ownerId).get();
      final ids = List<String>.from(
          (d.data()?['clinicIds'] as List<dynamic>?) ?? const []);
      return ids.isEmpty ? null : ids.first;
    } catch (_) {
      return null;
    }
  }

  /// Adds a clinic to an owner's membership list so that clinic's staff may
  /// read them. Merges rather than overwrites — an owner can attend more than
  /// one clinic.
  Future<void> _enrolOwner(String ownerId, String clinicId) async {
    try {
      await _owners.doc(ownerId).update({
        'clinicIds': FieldValue.arrayUnion([clinicId]),
      });
    } catch (e) {
      debugPrint('could not enrol owner $ownerId at $clinicId: $e');
    }
  }

  Future<void> updatePet(String petId, Map<String, dynamic> data) async {
    await _pets.doc(petId).update(data);
    await syncPublicCard(petId);
    _petNameCache.remove(petId); // name may have changed
    await _audit(
      action: AuditLog.actionUpdate,
      collection: 'pets',
      docId: petId,
      petId: petId,
      summary: 'Edited pet details',
      details: {'fields': data.keys.toList()},
    );
  }

  Future<void> setPetPhoto(String petId, String url) async {
    await _pets.doc(petId).update({'photoUrl': url});
    await syncPublicCard(petId);
    await _audit(
      action: AuditLog.actionUpdate,
      collection: 'pets',
      docId: petId,
      petId: petId,
      summary: 'Changed the pet photo',
    );
  }

  Future<void> addWeightEntry(String petId, WeightEntry entry) async {
    await _pets
        .doc(petId)
        .update({'weightLog': FieldValue.arrayUnion([entry.toMap()])});
    await _audit(
      action: AuditLog.actionUpdate,
      collection: 'pets',
      docId: petId,
      petId: petId,
      summary: 'Logged weight ${entry.weightKg} kg',
      details: {'weightKg': entry.weightKg, 'source': entry.source},
    );
  }

  // ---------------------------------------------------------- vet search ----
  /// Vet-panel search. Scoped to the caller's own clinic — the rules would
  /// reject an unscoped query outright, which is the behaviour we want.
  Future<List<Pet>> searchPetsByName(String query) async {
    final clinic = _actorClinicId;
    if (clinic == null && !_actorIsAdmin) return [];
    final q = query.trim().toLowerCase();
    final base = _actorIsAdmin
        ? _pets.limit(300)
        : _pets.where('clinicId', isEqualTo: clinic).limit(300);
    final snap = await base.get();
    final pets = snap.docs.map(Pet.fromDoc).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    if (q.isEmpty) return pets;
    return pets.where((p) => p.name.toLowerCase().contains(q)).toList();
  }

  Future<List<Pet>> searchPetsByOwnerPhone(String phone) async {
    final raw = phone.trim();
    if (raw.isEmpty) return [];

    // Owner phones are stored as E.164 from Firebase Auth (e.g. +919876543210).
    // Staff type numbers freely ("98765 43210", "9876543210", "+91 98765…"),
    // so match against a few normalized candidates rather than exact input.
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    final candidates = <String>{raw};
    if (raw.startsWith('+')) candidates.add('+$digits');
    if (digits.length >= 10) {
      final last10 = digits.substring(digits.length - 10);
      candidates.add('+91$last10'); // default country code (India)
      if (digits.length > 10) candidates.add('+$digits');
    }

    final clinic = _actorClinicId;
    if (clinic == null && !_actorIsAdmin) return [];

    // Scoped by clinic first (the rules only permit reading this clinic's
    // owners), then matched on phone in memory — a single-field array index
    // Firestore maintains automatically, so no composite index is needed.
    // An admin reads across clinics, so they skip the filter.
    final owners = await (_actorIsAdmin
            ? _owners.limit(500)
            : _owners.where('clinicIds', arrayContains: clinic).limit(500))
        .get();
    final ownerIds = owners.docs
        .where((d) => candidates.contains((d.data()['phone'] as String?) ?? ''))
        .map((d) => d.id)
        .toSet();
    if (ownerIds.isEmpty) return [];

    final ids = ownerIds.toList();
    final result = <Pet>[];
    for (var i = 0; i < ids.length; i += 10) {
      final end = (i + 10) < ids.length ? i + 10 : ids.length;
      final chunk = ids.sublist(i, end);
      final petsSnap = await (_actorIsAdmin
              ? _pets.where('ownerId', whereIn: chunk)
              : _pets
                  .where('clinicId', isEqualTo: clinic)
                  .where('ownerId', whereIn: chunk))
          .get();
      result.addAll(petsSnap.docs.map(Pet.fromDoc));
    }
    return result;
  }

  // ------------------------------------------------ clinical read streams ----
  /// Builds a per-pet clinical query that Firestore will actually accept.
  ///
  /// Rules are NOT filters: Firestore rejects a query unless its constraints
  /// prove the read rule holds for every possible result — it does not check
  /// the documents that come back. Staff match on `clinicId`, so a petId-only
  /// query is refused outright (even when the pet has no records at all).
  /// Owners match via ownsPet(), which the petId constraint already satisfies,
  /// and admins match unconditionally — so neither needs the extra filter.
  Query<Map<String, dynamic>> _petScoped(
      CollectionReference<Map<String, dynamic>> coll, String petId) {
    final q = coll.where('petId', isEqualTo: petId);
    if (_actorRole == 'staff' && _actorClinicId != null) {
      return q.where('clinicId', isEqualTo: _actorClinicId);
    }
    return q;
  }

  Stream<List<Vaccination>> streamVaccinations(String petId) => _petScoped(_vaccinations, petId)
      .snapshots()
      .map((s) => s.docs.map(Vaccination.fromDoc).toList()
        ..sort((a, b) => _descDate(a.dateGiven, b.dateGiven)));

  Stream<List<Deworming>> streamDewormings(String petId) => _petScoped(_dewormings, petId)
      .snapshots()
      .map((s) => s.docs.map(Deworming.fromDoc).toList()
        ..sort((a, b) => _descDate(a.dateGiven, b.dateGiven)));

  Stream<List<Medication>> streamMedications(String petId) => _petScoped(_medications, petId)
      .snapshots()
      .map((s) => s.docs.map(Medication.fromDoc).toList()
        ..sort((a, b) => _descDate(a.startDate, b.startDate)));

  Stream<List<Visit>> streamVisits(String petId) => _petScoped(_visits, petId)
      .snapshots()
      .map((s) => s.docs.map(Visit.fromDoc).toList()
        ..sort((a, b) => _descDate(a.date, b.date)));

  Stream<List<Report>> streamReports(String petId) => _petScoped(_reports, petId)
      .snapshots()
      .map((s) => s.docs.map(Report.fromDoc).toList()
        ..sort((a, b) => _descDate(a.date, b.date)));

  Future<Report?> getReport(String reportId) async {
    final d = await _reports.doc(reportId).get();
    return d.exists ? Report.fromDoc(d) : null;
  }

  // one-time getters (used for PDF export + reminders aggregation)
  Future<List<Vaccination>> getVaccinations(String petId) async =>
      (await _petScoped(_vaccinations, petId).get())
          .docs
          .map(Vaccination.fromDoc)
          .toList();

  Future<List<Deworming>> getDewormings(String petId) async =>
      (await _petScoped(_dewormings, petId).get())
          .docs
          .map(Deworming.fromDoc)
          .toList();

  Future<List<Medication>> getMedications(String petId) async =>
      (await _petScoped(_medications, petId).get())
          .docs
          .map(Medication.fromDoc)
          .toList();

  Future<List<Visit>> getVisits(String petId) async =>
      (await _petScoped(_visits, petId).get())
          .docs
          .map(Visit.fromDoc)
          .toList();

  // ------------------------------------------------------ clinical writes ----
  // [source] is 'vet' for clinic-entered records (verified automatically) or
  // 'owner' for self-reported history (verified:false until a vet confirms it).
  Future<void> addVisit({
    required String petId,
    required DateTime date,
    required String complaint,
    required String diagnosis,
    required String treatment,
    String? vetId,
    DateTime? nextVisitRecommended,
  }) async {
    final ref = await _visits.add({
      'petId': petId,
      'clinicId': await _clinicFor(petId),
      'date': dateToTs(date),
      'complaint': complaint,
      'diagnosis': diagnosis,
      'treatment': treatment,
      'vetId': vetId,
      'nextVisitRecommended': dateToTs(nextVisitRecommended),
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _audit(
      action: AuditLog.actionCreate,
      collection: 'visits',
      docId: ref.id,
      petId: petId,
      summary: 'Recorded a visit: ${diagnosis.isEmpty ? complaint : diagnosis}',
      details: {'complaint': complaint, 'diagnosis': diagnosis, 'treatment': treatment},
    );
  }

  Future<void> addVaccination({
    required String petId,
    required String vaccineType,
    required DateTime dateGiven,
    required DateTime nextDueDate,
    String? vetId,
    String source = 'vet',
  }) async {
    final ref = await _vaccinations.add({
      'petId': petId,
      'clinicId': await _clinicFor(petId),
      'vaccineType': vaccineType,
      'dateGiven': dateToTs(dateGiven),
      'nextDueDate': dateToTs(nextDueDate),
      'vetId': vetId,
      'source': source,
      'verified': source == 'vet',
    });
    // Rabies status is shown on the public card (verified entries only).
    await syncPublicCard(petId);
    await _audit(
      action: AuditLog.actionCreate,
      collection: 'vaccinations',
      docId: ref.id,
      petId: petId,
      summary: source == 'vet'
          ? 'Gave $vaccineType vaccination'
          : 'Self-reported a $vaccineType vaccination (unverified)',
      details: {'vaccineType': vaccineType, 'source': source},
    );
  }

  Future<void> addDeworming({
    required String petId,
    required DateTime dateGiven,
    required DateTime nextDueDate,
    String? vetId,
    String source = 'vet',
  }) async {
    final ref = await _dewormings.add({
      'petId': petId,
      'clinicId': await _clinicFor(petId),
      'dateGiven': dateToTs(dateGiven),
      'nextDueDate': dateToTs(nextDueDate),
      'vetId': vetId,
      'source': source,
      'verified': source == 'vet',
    });
    await _audit(
      action: AuditLog.actionCreate,
      collection: 'dewormings',
      docId: ref.id,
      petId: petId,
      summary: source == 'vet'
          ? 'Gave a deworming dose'
          : 'Self-reported a deworming dose (unverified)',
      details: {'source': source},
    );
  }

  Future<void> addMedication({
    required String petId,
    required String drugName,
    required String dose,
    required String frequency,
    required DateTime startDate,
    int? durationDays,
    DateTime? endDate,
    String? vetId,
    String? notes,
    String source = 'vet',
  }) async {
    final schedule = computeMedicationSchedule(
      startDate: startDate,
      durationDays: durationDays,
      endDate: endDate,
      frequency: frequency,
    );
    return _medications.add({
      'petId': petId,
      'clinicId': await _clinicFor(petId),
      'drugName': drugName,
      'dose': dose,
      'frequency': frequency,
      'startDate': dateToTs(startDate),
      'durationDays': durationDays,
      'endDate': dateToTs(schedule.endDate),
      'nextDoseAt': dateToTs(schedule.nextDoseAt),
      'active': schedule.active,
      'vetId': vetId,
      'notes': notes,
      'source': source,
      'verified': source == 'vet',
    }).then((ref) => _audit(
          action: AuditLog.actionCreate,
          collection: 'medications',
          docId: ref.id,
          petId: petId,
          summary: source == 'vet'
              ? 'Prescribed $drugName $dose, $frequency'
              : 'Self-reported $drugName (unverified)',
          details: {'drugName': drugName, 'dose': dose, 'frequency': frequency},
        ));
  }

  /// Flips an owner-reported clinical entry to verified (staff only, enforced
  /// by rules). Once verified it feeds reminders + the Pet ID like a clinic
  /// entry — so re-sync the public card for vaccinations.
  Future<void> verifyClinicalEntry({
    required String collection,
    required String docId,
    required String petId,
  }) async {
    const allowed = {'vaccinations', 'dewormings', 'medications'};
    if (!allowed.contains(collection)) {
      throw ArgumentError('Not a verifiable collection: $collection');
    }
    await _db.collection(collection).doc(docId).update({'verified': true});
    if (collection == 'vaccinations') await syncPublicCard(petId);
    await _audit(
      action: AuditLog.actionUpdate,
      collection: collection,
      docId: docId,
      petId: petId,
      summary: 'Verified an owner-reported ${collection.substring(0, collection.length - 1)} entry',
    );
  }

  Future<void> addReport({
    required String petId,
    required String fileUrl,
    required String type,
    required String uploadedBy,
    String? note,
  }) async {
    final ref = await _reports.add({
      'petId': petId,
      'clinicId': await _clinicFor(petId),
      'fileUrl': fileUrl,
      'type': type,
      'uploadedBy': uploadedBy,
      'date': FieldValue.serverTimestamp(),
      'note': note,
    });
    await _audit(
      action: AuditLog.actionCreate,
      collection: 'reports',
      docId: ref.id,
      petId: petId,
      summary: 'Uploaded a $type report',
      details: {'type': type, 'uploadedBy': uploadedBy},
    );
  }

  // ------------------------------------------------------- public card ----
  /// Rebuilds the publicly readable share-card snapshot for a pet. Kept in a
  /// separate `publicCards/{shareId}` doc so Firestore rules can allow
  /// unauthenticated reads of just the card without opening up `pets`.
  /// Never throws: the primary write it follows must not be rolled back by a
  /// mirror failure.
  Future<void> syncPublicCard(String petId) async {
    try {
      final pet = await getPet(petId);
      final shareId = pet?.shareId;
      if (pet == null || shareId == null || shareId.isEmpty) return;
      final vaccinations = await getVaccinations(petId);
      DateTime? rabies;
      for (final v in vaccinations) {
        // Only clinic-verified vaccinations drive the official Pet ID status.
        if (v.verified &&
            v.vaccineType.toLowerCase().contains('rabies') &&
            v.nextDueDate != null) {
          if (rabies == null || v.nextDueDate!.isAfter(rabies)) {
            rabies = v.nextDueDate;
          }
        }
      }
      // Denormalize the clinic name so the public card is branded without the
      // viewer needing to read the clinics collection.
      String? clinicName;
      String? clinicLogo;
      if (pet.clinicId != null) {
        final c = await getClinic(pet.clinicId!);
        clinicName = c?.name;
        clinicLogo = c?.logoUrl;
      }
      await _publicCards.doc(shareId).set({
        'petId': petId,
        'clinicName': clinicName,
        'clinicLogoUrl': clinicLogo,
        'name': pet.name,
        'species': pet.species,
        'breed': pet.breed,
        'dob': pet.dob?.toIso8601String(),
        'photoUrl': pet.photoUrl,
        'microchip': pet.microchipNumber,
        'rabiesTag': pet.rabiesTagNumber,
        'shareId': shareId,
        'rabiesValidTill': rabies?.toIso8601String(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('publicCards sync failed for $petId: $e');
    }
  }

  /// Unauthenticated read of the public share card.
  Future<Map<String, dynamic>?> getPublicCard(String shareId) async =>
      (await _publicCards.doc(shareId).get()).data();

  // ---------------------------------------------------------- reference ----
  Future<Clinic?> getClinic(String clinicId) async {
    final d = await _clinics.doc(clinicId).get();
    return d.exists ? Clinic.fromDoc(d) : null;
  }

  Future<Vet?> getVet(String vetId) async {
    final d = await _vets.doc(vetId).get();
    return d.exists ? Vet.fromDoc(d) : null;
  }

  Future<List<Vet>> getVets() async =>
      (await _vets.get()).docs.map(Vet.fromDoc).toList();

  // -------------------------------------------------------- appointments ----
  Future<String> createAppointment({
    required String petId,
    required String ownerId,
    required String type,
    required DateTime requestedSlot,
    String? vetId,
    String reason = '',
  }) async {
    final ref = await _appointments.add({
      'petId': petId,
      'clinicId': await _clinicFor(petId),
      'ownerId': ownerId,
      'vetId': vetId,
      'type': type,
      'requestedSlot': dateToTs(requestedSlot),
      'status': 'Requested',
      'reason': reason,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _audit(
      action: AuditLog.actionCreate,
      collection: 'appointments',
      docId: ref.id,
      petId: petId,
      summary: 'Requested a $type appointment',
      details: {'type': type, 'reason': reason},
    );
    return ref.id;
  }

  Stream<List<Appointment>> streamAppointmentsForOwner(String ownerId) =>
      _appointments
          .where('ownerId', isEqualTo: ownerId)
          .snapshots()
          .map((s) => s.docs.map(Appointment.fromDoc).toList()
            ..sort((a, b) => _descDate(a.requestedSlot, b.requestedSlot)));

  /// This clinic's appointments, newest slot first.
  Stream<List<Appointment>> streamAllAppointments() => (_actorIsAdmin
          ? _appointments
          : _appointments.where('clinicId', isEqualTo: _actorClinicId))
      .snapshots()
      .map((s) => s.docs.map(Appointment.fromDoc).toList()
        ..sort((a, b) => _descDate(a.requestedSlot, b.requestedSlot)));

  Future<Appointment?> getAppointment(String id) async {
    final d = await _appointments.doc(id).get();
    return d.exists ? Appointment.fromDoc(d) : null;
  }

  Future<void> setAppointmentStatus(String id, String status) async {
    await _appointments.doc(id).update({'status': status});
    await _audit(
      action: AuditLog.actionUpdate,
      collection: 'appointments',
      docId: id,
      petId: (await getAppointment(id))?.petId,
      summary: 'Marked an appointment $status',
      details: {'status': status},
    );
  }

  Future<void> cancelAppointment(String id) async {
    await _appointments.doc(id).update({'status': 'Cancelled'});
    await _audit(
      action: AuditLog.actionUpdate,
      collection: 'appointments',
      docId: id,
      petId: (await getAppointment(id))?.petId,
      summary: 'Cancelled an appointment',
      details: {'status': 'Cancelled'},
    );
  }

  // ----------------------------------------------------- teleconsultations ----
  // Keyed 1:1 by appointmentId.
  Stream<Teleconsultation?> streamTeleconsult(String appointmentId) =>
      _teleconsults.doc(appointmentId).snapshots().map(
          (d) => d.exists ? Teleconsultation.fromDoc(d) : null);

  Future<Teleconsultation?> getTeleconsult(String appointmentId) async {
    final d = await _teleconsults.doc(appointmentId).get();
    return d.exists ? Teleconsultation.fromDoc(d) : null;
  }

  /// Staff confirms a teleconsult and attaches the Meet/Zoom link.
  Future<void> setTeleconsultLink(String appointmentId, String link) async {
    await _teleconsults.doc(appointmentId).set({
      'appointmentId': appointmentId,
      'clinicId': _actorClinicId,
      'meetingLink': link.trim(),
    }, SetOptions(merge: true));
    await _audit(
      action: AuditLog.actionUpdate,
      collection: 'teleconsultations',
      docId: appointmentId,
      petId: (await getAppointment(appointmentId))?.petId,
      summary: 'Attached a video-call link',
    );
  }

  Future<void> saveTeleconsultNotes({
    required String appointmentId,
    required String notes,
    required bool followUpRequired,
  }) async {
    await _teleconsults.doc(appointmentId).set({
      'appointmentId': appointmentId,
      'clinicId': _actorClinicId,
      'notes': notes,
      'followUpRequired': followUpRequired,
      'completedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await _audit(
      action: AuditLog.actionUpdate,
      collection: 'teleconsultations',
      docId: appointmentId,
      petId: (await getAppointment(appointmentId))?.petId,
      summary: 'Saved teleconsult notes',
      details: {'followUpRequired': followUpRequired},
    );
  }

  // ---------------------------------------------------- second opinions ----
  Future<String> createSecondOpinion({
    required String petId,
    required String ownerId,
    required String reportId,
    num? feeAmount,
  }) async {
    final ref = await _secondOpinions.add({
      'petId': petId,
      'clinicId': await _clinicFor(petId),
      'ownerId': ownerId,
      'reportId': reportId,
      'status': SecondOpinionRequest.statusRequested,
      'opinionText': '',
      'reviewingVetId': null,
      'requestedAt': FieldValue.serverTimestamp(),
      'completedAt': null,
      'feeAmount': feeAmount,
    });
    await _audit(
      action: AuditLog.actionCreate,
      collection: 'secondOpinionRequests',
      docId: ref.id,
      petId: petId,
      summary: 'Requested a second opinion',
      details: {'reportId': reportId},
    );
    return ref.id;
  }

  Stream<List<SecondOpinionRequest>> streamSecondOpinionsForOwner(
          String ownerId) =>
      _secondOpinions
          .where('ownerId', isEqualTo: ownerId)
          .snapshots()
          .map((s) => s.docs.map(SecondOpinionRequest.fromDoc).toList()
            ..sort((a, b) => _descDate(a.requestedAt, b.requestedAt)));

  /// Pending requests for the clinic queue (oldest first).
  Stream<List<SecondOpinionRequest>> streamSecondOpinionQueue() =>
      (_actorIsAdmin
              ? _secondOpinions
              : _secondOpinions.where('clinicId', isEqualTo: _actorClinicId))
          .snapshots()
          .map((s) => s.docs
              .map(SecondOpinionRequest.fromDoc)
              .where((r) => !r.isCompleted) // pending queue, filtered in memory
              .toList()
            ..sort((a, b) => _descDate(b.requestedAt, a.requestedAt)));

  Stream<List<SecondOpinionRequest>> streamSecondOpinionsForReport(
          String reportId) =>
      ((_actorRole == 'staff' && _actorClinicId != null)
              ? _secondOpinions
                  .where('reportId', isEqualTo: reportId)
                  .where('clinicId', isEqualTo: _actorClinicId)
              : _secondOpinions.where('reportId', isEqualTo: reportId))
          .snapshots()
          .map((s) => s.docs.map(SecondOpinionRequest.fromDoc).toList());

  Future<SecondOpinionRequest?> getSecondOpinion(String id) async {
    final d = await _secondOpinions.doc(id).get();
    return d.exists ? SecondOpinionRequest.fromDoc(d) : null;
  }

  Future<void> markSecondOpinionInReview(String id, String vetId) async {
    await _secondOpinions.doc(id).update({
      'status': SecondOpinionRequest.statusInReview,
      'reviewingVetId': vetId,
    });
    await _audit(
      action: AuditLog.actionUpdate,
      collection: 'secondOpinionRequests',
      docId: id,
      petId: (await getSecondOpinion(id))?.petId,
      summary: 'Took a second opinion into review',
    );
  }

  Future<void> submitSecondOpinion({
    required String id,
    required String opinionText,
    required String vetId,
  }) async {
    await _secondOpinions.doc(id).update({
      'status': SecondOpinionRequest.statusCompleted,
      'opinionText': opinionText,
      'reviewingVetId': vetId,
      'completedAt': FieldValue.serverTimestamp(),
    });
    await _audit(
      action: AuditLog.actionUpdate,
      collection: 'secondOpinionRequests',
      docId: id,
      petId: (await getSecondOpinion(id))?.petId,
      summary: 'Submitted a second opinion',
    );
  }

  int _descDate(DateTime? a, DateTime? b) =>
      (b ?? DateTime(1900)).compareTo(a ?? DateTime(1900));
}
