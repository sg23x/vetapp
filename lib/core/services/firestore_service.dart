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

  // ---------------------------------------------------------------- role ----
  Future<bool> isStaff(String uid) async => (await _staff.doc(uid).get()).exists;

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
  }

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

  Future<void> giveConsent(String uid) =>
      _owners.doc(uid).update({'consentGivenAt': FieldValue.serverTimestamp()});

  Future<void> updateOwnerProfile(String uid, {String? name, String? area}) {
    final data = <String, dynamic>{};
    if (name != null) data['name'] = name;
    if (area != null) data['area'] = area;
    if (data.isEmpty) return Future.value();
    return _owners.doc(uid).update(data);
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
    final ref = _pets.doc();
    await ref.set({
      'ownerId': ownerId,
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
    await syncPublicCard(ref.id);
    return ref.id;
  }

  Future<void> updatePet(String petId, Map<String, dynamic> data) async {
    await _pets.doc(petId).update(data);
    await syncPublicCard(petId);
  }

  Future<void> setPetPhoto(String petId, String url) async {
    await _pets.doc(petId).update({'photoUrl': url});
    await syncPublicCard(petId);
  }

  Future<void> addWeightEntry(String petId, WeightEntry entry) => _pets
      .doc(petId)
      .update({'weightLog': FieldValue.arrayUnion([entry.toMap()])});

  // ---------------------------------------------------------- vet search ----
  Future<List<Pet>> searchPetsByName(String query) async {
    final q = query.trim().toLowerCase();
    final snap = await _pets.orderBy('name').limit(300).get();
    final pets = snap.docs.map(Pet.fromDoc).toList();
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

    final ownerIds = <String>{};
    // Firestore whereIn allows up to 30 values; we have at most a handful.
    final owners = await _owners
        .where('phone', whereIn: candidates.toList())
        .limit(30)
        .get();
    ownerIds.addAll(owners.docs.map((d) => d.id));
    if (ownerIds.isEmpty) return [];

    final ids = ownerIds.toList();
    final result = <Pet>[];
    for (var i = 0; i < ids.length; i += 10) {
      final end = (i + 10) < ids.length ? i + 10 : ids.length;
      final chunk = ids.sublist(i, end);
      final petsSnap = await _pets.where('ownerId', whereIn: chunk).get();
      result.addAll(petsSnap.docs.map(Pet.fromDoc));
    }
    return result;
  }

  // ------------------------------------------------ clinical read streams ----
  Stream<List<Vaccination>> streamVaccinations(String petId) => _vaccinations
      .where('petId', isEqualTo: petId)
      .snapshots()
      .map((s) => s.docs.map(Vaccination.fromDoc).toList()
        ..sort((a, b) => _descDate(a.dateGiven, b.dateGiven)));

  Stream<List<Deworming>> streamDewormings(String petId) => _dewormings
      .where('petId', isEqualTo: petId)
      .snapshots()
      .map((s) => s.docs.map(Deworming.fromDoc).toList()
        ..sort((a, b) => _descDate(a.dateGiven, b.dateGiven)));

  Stream<List<Medication>> streamMedications(String petId) => _medications
      .where('petId', isEqualTo: petId)
      .snapshots()
      .map((s) => s.docs.map(Medication.fromDoc).toList()
        ..sort((a, b) => _descDate(a.startDate, b.startDate)));

  Stream<List<Visit>> streamVisits(String petId) => _visits
      .where('petId', isEqualTo: petId)
      .snapshots()
      .map((s) => s.docs.map(Visit.fromDoc).toList()
        ..sort((a, b) => _descDate(a.date, b.date)));

  Stream<List<Report>> streamReports(String petId) => _reports
      .where('petId', isEqualTo: petId)
      .snapshots()
      .map((s) => s.docs.map(Report.fromDoc).toList()
        ..sort((a, b) => _descDate(a.date, b.date)));

  Future<Report?> getReport(String reportId) async {
    final d = await _reports.doc(reportId).get();
    return d.exists ? Report.fromDoc(d) : null;
  }

  // one-time getters (used for PDF export + reminders aggregation)
  Future<List<Vaccination>> getVaccinations(String petId) async =>
      (await _vaccinations.where('petId', isEqualTo: petId).get())
          .docs
          .map(Vaccination.fromDoc)
          .toList();

  Future<List<Deworming>> getDewormings(String petId) async =>
      (await _dewormings.where('petId', isEqualTo: petId).get())
          .docs
          .map(Deworming.fromDoc)
          .toList();

  Future<List<Medication>> getMedications(String petId) async =>
      (await _medications.where('petId', isEqualTo: petId).get())
          .docs
          .map(Medication.fromDoc)
          .toList();

  Future<List<Visit>> getVisits(String petId) async =>
      (await _visits.where('petId', isEqualTo: petId).get())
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
  }) =>
      _visits.add({
        'petId': petId,
        'date': dateToTs(date),
        'complaint': complaint,
        'diagnosis': diagnosis,
        'treatment': treatment,
        'vetId': vetId,
        'nextVisitRecommended': dateToTs(nextVisitRecommended),
        'createdAt': FieldValue.serverTimestamp(),
      });

  Future<void> addVaccination({
    required String petId,
    required String vaccineType,
    required DateTime dateGiven,
    required DateTime nextDueDate,
    String? vetId,
    String source = 'vet',
  }) async {
    await _vaccinations.add({
      'petId': petId,
      'vaccineType': vaccineType,
      'dateGiven': dateToTs(dateGiven),
      'nextDueDate': dateToTs(nextDueDate),
      'vetId': vetId,
      'source': source,
      'verified': source == 'vet',
    });
    // Rabies status is shown on the public card (verified entries only).
    await syncPublicCard(petId);
  }

  Future<void> addDeworming({
    required String petId,
    required DateTime dateGiven,
    required DateTime nextDueDate,
    String? vetId,
    String source = 'vet',
  }) =>
      _dewormings.add({
        'petId': petId,
        'dateGiven': dateToTs(dateGiven),
        'nextDueDate': dateToTs(nextDueDate),
        'vetId': vetId,
        'source': source,
        'verified': source == 'vet',
      });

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
  }) {
    final schedule = computeMedicationSchedule(
      startDate: startDate,
      durationDays: durationDays,
      endDate: endDate,
      frequency: frequency,
    );
    return _medications.add({
      'petId': petId,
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
    });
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
  }

  Future<void> addReport({
    required String petId,
    required String fileUrl,
    required String type,
    required String uploadedBy,
    String? note,
  }) =>
      _reports.add({
        'petId': petId,
        'fileUrl': fileUrl,
        'type': type,
        'uploadedBy': uploadedBy,
        'date': FieldValue.serverTimestamp(),
        'note': note,
      });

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
      await _publicCards.doc(shareId).set({
        'petId': petId,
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
      'ownerId': ownerId,
      'vetId': vetId,
      'type': type,
      'requestedSlot': dateToTs(requestedSlot),
      'status': 'Requested',
      'reason': reason,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Stream<List<Appointment>> streamAppointmentsForOwner(String ownerId) =>
      _appointments
          .where('ownerId', isEqualTo: ownerId)
          .snapshots()
          .map((s) => s.docs.map(Appointment.fromDoc).toList()
            ..sort((a, b) => _descDate(a.requestedSlot, b.requestedSlot)));

  /// All clinic appointments (single-clinic model), newest slot first.
  Stream<List<Appointment>> streamAllAppointments() => _appointments
      .snapshots()
      .map((s) => s.docs.map(Appointment.fromDoc).toList()
        ..sort((a, b) => _descDate(a.requestedSlot, b.requestedSlot)));

  Future<Appointment?> getAppointment(String id) async {
    final d = await _appointments.doc(id).get();
    return d.exists ? Appointment.fromDoc(d) : null;
  }

  Future<void> setAppointmentStatus(String id, String status) =>
      _appointments.doc(id).update({'status': status});

  Future<void> cancelAppointment(String id) =>
      _appointments.doc(id).update({'status': 'Cancelled'});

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
  Future<void> setTeleconsultLink(String appointmentId, String link) =>
      _teleconsults.doc(appointmentId).set({
        'appointmentId': appointmentId,
        'meetingLink': link.trim(),
      }, SetOptions(merge: true));

  Future<void> saveTeleconsultNotes({
    required String appointmentId,
    required String notes,
    required bool followUpRequired,
  }) =>
      _teleconsults.doc(appointmentId).set({
        'appointmentId': appointmentId,
        'notes': notes,
        'followUpRequired': followUpRequired,
        'completedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

  // ---------------------------------------------------- second opinions ----
  Future<String> createSecondOpinion({
    required String petId,
    required String ownerId,
    required String reportId,
    num? feeAmount,
  }) async {
    final ref = await _secondOpinions.add({
      'petId': petId,
      'ownerId': ownerId,
      'reportId': reportId,
      'status': SecondOpinionRequest.statusRequested,
      'opinionText': '',
      'reviewingVetId': null,
      'requestedAt': FieldValue.serverTimestamp(),
      'completedAt': null,
      'feeAmount': feeAmount,
    });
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
      _secondOpinions
          .where('status', whereIn: [
            SecondOpinionRequest.statusRequested,
            SecondOpinionRequest.statusInReview,
          ])
          .snapshots()
          .map((s) => s.docs.map(SecondOpinionRequest.fromDoc).toList()
            ..sort((a, b) => _descDate(b.requestedAt, a.requestedAt)));

  Stream<List<SecondOpinionRequest>> streamSecondOpinionsForReport(
          String reportId) =>
      _secondOpinions
          .where('reportId', isEqualTo: reportId)
          .snapshots()
          .map((s) => s.docs.map(SecondOpinionRequest.fromDoc).toList());

  Future<SecondOpinionRequest?> getSecondOpinion(String id) async {
    final d = await _secondOpinions.doc(id).get();
    return d.exists ? SecondOpinionRequest.fromDoc(d) : null;
  }

  Future<void> markSecondOpinionInReview(String id, String vetId) =>
      _secondOpinions.doc(id).update({
        'status': SecondOpinionRequest.statusInReview,
        'reviewingVetId': vetId,
      });

  Future<void> submitSecondOpinion({
    required String id,
    required String opinionText,
    required String vetId,
  }) =>
      _secondOpinions.doc(id).update({
        'status': SecondOpinionRequest.statusCompleted,
        'opinionText': opinionText,
        'reviewingVetId': vetId,
        'completedAt': FieldValue.serverTimestamp(),
      });

  int _descDate(DateTime? a, DateTime? b) =>
      (b ?? DateTime(1900)).compareTo(a ?? DateTime(1900));
}
