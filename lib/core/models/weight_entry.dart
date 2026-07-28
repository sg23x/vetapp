import '../utils/converters.dart';

/// A single point in a pet's weight trend (spec: pets.weightLog).
/// [source] distinguishes clinic-recorded ("vet") from owner-logged ("owner")
/// entries so self-reported data is visually separable on the trend.
class WeightEntry {
  final DateTime? date;
  final double weightKg;
  final String source; // 'vet' | 'owner'

  const WeightEntry({
    required this.date,
    required this.weightKg,
    this.source = 'vet',
  });

  bool get isOwnerLogged => source == 'owner';

  factory WeightEntry.fromMap(Map<String, dynamic> m) => WeightEntry(
        date: tsToDate(m['date']),
        weightKg: (m['weightKg'] as num?)?.toDouble() ?? 0,
        // Legacy entries (pre-v1.1) had no source — treat as clinic-recorded.
        source: m['source'] ?? 'vet',
      );

  Map<String, dynamic> toMap() => {
        'date': dateToTs(date),
        'weightKg': weightKg,
        'source': source,
      };
}
