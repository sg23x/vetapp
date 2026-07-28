import 'package:flutter_test/flutter_test.dart';
import 'package:petapp/core/constants/vaccine_presets.dart';
import 'package:petapp/core/utils/schedule_utils.dart';

void main() {
  group('dewormingIntervalDays', () {
    test('under 6 months → monthly (30 days)', () {
      final dob = DateTime(2026, 5, 1);
      final asOf = DateTime(2026, 7, 1); // ~2 months old
      expect(dewormingIntervalDays(dob, asOf: asOf), 30);
    });

    test('adult → every 3 months (90 days)', () {
      final dob = DateTime(2022, 1, 1);
      final asOf = DateTime(2026, 7, 1);
      expect(dewormingIntervalDays(dob, asOf: asOf), 90);
    });

    test('unknown dob defaults to 90 days', () {
      expect(dewormingIntervalDays(null), 90);
    });
  });

  group('computeMedicationSchedule', () {
    test('active within course; N-day course ends on the Nth dose day', () {
      final start = DateTime(2026, 7, 1);
      final now = DateTime(2026, 7, 3);
      final s = computeMedicationSchedule(
        startDate: start,
        durationDays: 10,
        frequency: 'Once daily',
        now: now,
      );
      expect(s.active, isTrue);
      // A 10-day course starting Jul 1 covers Jul 1–10 (last dose day = 10).
      expect(s.endDate!.day, 10);
      // next dose should not be in the past
      expect(s.nextDoseAt.isBefore(now), isFalse);
    });

    test('inactive once past the end date', () {
      final start = DateTime(2026, 6, 1);
      final now = DateTime(2026, 7, 1);
      final s = computeMedicationSchedule(
        startDate: start,
        durationDays: 5,
        frequency: 'Once daily',
        now: now,
      );
      expect(s.active, isFalse);
    });

    test('active on the final dose day (no premature expiry)', () {
      final start = DateTime(2026, 7, 1);
      final s = computeMedicationSchedule(
        startDate: start,
        durationDays: 5, // Jul 1–5
        frequency: 'Once daily',
        now: DateTime(2026, 7, 5, 18), // evening of last day
      );
      expect(s.active, isTrue);
    });

    test('no duration and no end ⇒ open-ended, stays active', () {
      final s = computeMedicationSchedule(
        startDate: DateTime(2026, 7, 1),
        frequency: 'Once daily',
        now: DateTime(2027, 1, 1),
      );
      expect(s.endDate, isNull);
      expect(s.active, isTrue);
    });

    test('weekly frequency steps by 7 days', () {
      expect(doseIntervalDays('Weekly'), 7);
      expect(doseIntervalDays('Monthly'), 30);
      expect(doseIntervalDays('BID'), 1);
    });
  });

  group('VaccinePresets', () {
    test('dog presets exclude cat vaccines', () {
      final dog = VaccinePresets.forSpecies('Dog');
      expect(dog.any((v) => v.name.contains('FVRCP')), isFalse);
      expect(dog.any((v) => v.name == 'Rabies'), isTrue);
    });

    test('rabies default interval is one year', () {
      expect(VaccinePresets.byName('Rabies')?.intervalDays, 365);
    });
  });
}
