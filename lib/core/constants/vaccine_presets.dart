/// Preset vaccine schedule for auto-fill of the "next due date" (spec 6.5).
/// These are standard defaults only — the vet can override on entry.
class VaccinePreset {
  final String species; // 'Dog' or 'Cat'
  final String name;
  final int intervalDays; // default interval to next due
  const VaccinePreset(this.species, this.name, this.intervalDays);
}

class VaccinePresets {
  static const List<VaccinePreset> all = [
    // Dogs
    VaccinePreset('Dog', 'Puppy DHPPi (series)', 21), // 3–4 weeks after previous dose
    VaccinePreset('Dog', 'Rabies', 365), // 3-year vaccines exist — override if used
    VaccinePreset('Dog', 'DHPPi/DHLPP (adult booster)', 365),
    VaccinePreset('Dog', 'Leptospirosis', 365),
    VaccinePreset('Dog', 'Kennel cough (Bordetella)', 365),
    // Cats
    VaccinePreset('Cat', 'FVRCP (series, kittens)', 21),
    VaccinePreset('Cat', 'FVRCP (adult booster)', 365),
    VaccinePreset('Cat', 'Rabies', 365),
    VaccinePreset('Cat', 'FeLV', 365),
  ];

  /// Vaccines offered for a given species. 'Other' species sees the full list,
  /// de-duplicated by name so the picker never holds two options with the same
  /// value (e.g. Dog "Rabies" and Cat "Rabies"), which would crash a
  /// DropdownButton's unique-value assertion.
  static List<VaccinePreset> forSpecies(String species) {
    final s = species.toLowerCase();
    if (s == 'dog') return all.where((v) => v.species == 'Dog').toList();
    if (s == 'cat') return all.where((v) => v.species == 'Cat').toList();
    final seen = <String>{};
    return all.where((v) => seen.add(v.name)).toList();
  }

  static VaccinePreset? byName(String name) {
    for (final v in all) {
      if (v.name == name) return v;
    }
    return null;
  }
}
