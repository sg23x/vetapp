// Preset auto-fill logic for deworming and medication scheduling.
// See spec sections 6.6 (deworming) and 6.7 (medication).

/// Deworming next-due interval:
///  - puppies/kittens under ~6 months → monthly (30 days)
///  - adults → every 3 months (90 days)
/// Falls back to 90 days when DOB is unknown.
int dewormingIntervalDays(DateTime? dob, {DateTime? asOf}) {
  final now = asOf ?? DateTime.now();
  if (dob == null) return 90;
  final ageDays = now.difference(dob).inDays;
  return ageDays < 183 ? 30 : 90;
}

/// Days between doses used for reminder scheduling. The daily reminder engine
/// cannot fire intra-day, so BID/TID collapse to a single daily reminder.
int doseIntervalDays(String frequency) {
  switch (frequency.toLowerCase()) {
    case 'weekly':
      return 7;
    case 'monthly':
      return 30;
    default:
      return 1; // Once daily / BID / TID
  }
}

class MedicationSchedule {
  /// Null for an open-ended course (no duration and no explicit end).
  final DateTime? endDate;
  final DateTime nextDoseAt;
  final bool active;
  const MedicationSchedule({
    required this.endDate,
    required this.nextDoseAt,
    required this.active,
  });
}

DateTime _atMorning(DateTime d) => DateTime(d.year, d.month, d.day, 9);
DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Compute a medication's end date, next dose time and active flag.
/// Provide [durationDays], an explicit [endDate], or neither (open-ended).
/// The reminder Cloud Function advances [nextDoseAt] and flips [active] daily.
MedicationSchedule computeMedicationSchedule({
  required DateTime startDate,
  int? durationDays,
  DateTime? endDate,
  required String frequency,
  DateTime? now,
}) {
  final n = now ?? DateTime.now();
  final start = _atMorning(startDate);

  // Resolve the course end. An N-day course covers N dose days: the last dose
  // day is start + (N-1). No duration and no explicit end ⇒ open-ended.
  DateTime? end;
  if (endDate != null) {
    end = _atMorning(endDate);
  } else if (durationDays != null && durationDays > 0) {
    end = start.add(Duration(days: durationDays - 1));
  }

  final interval = doseIntervalDays(frequency);
  var next = start;
  // Advance to the first dose that is not in the past.
  while (next.isBefore(n)) {
    next = next.add(Duration(days: interval));
  }

  // Active through the whole of the last dose day (compare by date, so a dose
  // recorded earlier in the day doesn't flip it off by afternoon). Open-ended
  // courses stay active until an end is set.
  final active = end == null || !_dateOnly(n).isAfter(_dateOnly(end));
  return MedicationSchedule(endDate: end, nextDoseAt: next, active: active);
}
