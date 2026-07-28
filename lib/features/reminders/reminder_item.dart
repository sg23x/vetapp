import '../../core/models/deworming.dart';
import '../../core/models/pet.dart';
import '../../core/models/vaccination.dart';
import '../../core/models/visit.dart';
import '../../core/services/firestore_service.dart';

enum ReminderKind { vaccination, deworming, medication, visit }

class ReminderItem {
  final ReminderKind kind;
  final String petId;
  final String petName;
  final String title;
  final DateTime dueDate;

  const ReminderItem({
    required this.kind,
    required this.petId,
    required this.petName,
    required this.title,
    required this.dueDate,
  });

  String get kindLabel {
    switch (kind) {
      case ReminderKind.vaccination:
        return 'Vaccination';
      case ReminderKind.deworming:
        return 'Deworming';
      case ReminderKind.medication:
        return 'Medication';
      case ReminderKind.visit:
        return 'Checkup';
    }
  }
}

/// Aggregates upcoming due items (vaccinations, dewormings, active meds) for
/// one or many pets — powers the dashboard preview and the Reminders screen.
class RemindersRepository {
  final FirestoreService db;
  RemindersRepository(this.db);

  Future<List<ReminderItem>> forPet(Pet pet) async {
    final items = <ReminderItem>[];

    // Only clinic-verified records drive reminders — owner-reported entries
    // stay in the history but never fire a reminder until a vet confirms them.
    // And only the most recent shot of each vaccine type matters (a booster
    // supersedes the previous dose).
    final latestByType = <String, ({DateTime given, Vaccination v})>{};
    for (final v in await db.getVaccinations(pet.petId)) {
      if (!v.verified || v.nextDueDate == null) continue;
      final key = v.vaccineType.toLowerCase();
      final given = v.dateGiven ?? v.nextDueDate!;
      final current = latestByType[key];
      if (current == null || given.isAfter(current.given)) {
        latestByType[key] = (given: given, v: v);
      }
    }
    for (final entry in latestByType.values) {
      items.add(ReminderItem(
        kind: ReminderKind.vaccination,
        petId: pet.petId,
        petName: pet.name,
        title: entry.v.vaccineType,
        dueDate: entry.v.nextDueDate!,
      ));
    }

    // Likewise keep only the latest verified deworming record.
    Deworming? latestDeworm;
    DateTime? latestDewormGiven;
    for (final d in await db.getDewormings(pet.petId)) {
      if (!d.verified || d.nextDueDate == null) continue;
      final given = d.dateGiven ?? d.nextDueDate!;
      if (latestDewormGiven == null || given.isAfter(latestDewormGiven)) {
        latestDewormGiven = given;
        latestDeworm = d;
      }
    }
    if (latestDeworm != null) {
      items.add(ReminderItem(
        kind: ReminderKind.deworming,
        petId: pet.petId,
        petName: pet.name,
        title: 'Deworming',
        dueDate: latestDeworm.nextDueDate!,
      ));
    }

    for (final m in await db.getMedications(pet.petId)) {
      if (m.verified && m.active && m.nextDoseAt != null) {
        items.add(ReminderItem(
          kind: ReminderKind.medication,
          petId: pet.petId,
          petName: pet.name,
          title: m.drugName,
          dueDate: m.nextDoseAt!,
        ));
      }
    }

    // Visit reminder (v1.1): a vet's recommended next-visit date if set,
    // otherwise a general wellness nudge 12 months after the last visit.
    final visitDue = _nextVisitDue(await db.getVisits(pet.petId));
    if (visitDue != null) {
      items.add(ReminderItem(
        kind: ReminderKind.visit,
        petId: pet.petId,
        petName: pet.name,
        title: 'Checkup',
        dueDate: visitDue,
      ));
    }

    items.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    return items;
  }

  /// Next recommended checkup: the latest vet-set nextVisitRecommended, or a
  /// 12-month fallback from the most recent visit. Null when there are no
  /// visits to anchor to.
  DateTime? _nextVisitDue(List<Visit> visits) {
    if (visits.isEmpty) return null;
    DateTime? recommended;
    DateTime? lastVisit;
    for (final v in visits) {
      if (v.nextVisitRecommended != null &&
          (recommended == null ||
              v.nextVisitRecommended!.isAfter(recommended))) {
        recommended = v.nextVisitRecommended;
      }
      if (v.date != null && (lastVisit == null || v.date!.isAfter(lastVisit))) {
        lastVisit = v.date;
      }
    }
    if (recommended != null) return recommended;
    return lastVisit == null
        ? null
        : DateTime(lastVisit.year + 1, lastVisit.month, lastVisit.day);
  }

  Future<List<ReminderItem>> forPets(List<Pet> pets) async {
    final all = <ReminderItem>[];
    for (final p in pets) {
      all.addAll(await forPet(p));
    }
    all.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    return all;
  }
}
