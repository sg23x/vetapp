// Presets that cut visit entry to the ~60-second target in the plan.
//
// These are starting points, never prescriptions: every field stays editable
// after a template fills it, and the vet is expected to correct it. They exist
// so a busy OPD does not retype the same eight sentences all day.

/// A common presentation, with the wording a vet would otherwise type out.
class VisitTemplate {
  final String label; // shown in the picker
  final String complaint;
  final String diagnosis;
  final String treatment;
  const VisitTemplate(this.label, this.complaint, this.diagnosis, this.treatment);
}

class VisitTemplates {
  static const all = <VisitTemplate>[
    VisitTemplate('Routine checkup', 'Routine annual health check',
        'Clinically healthy', 'Vaccination status reviewed; weight recorded'),
    VisitTemplate('Vaccination visit', 'Presented for scheduled vaccination',
        'Fit for vaccination', 'Vaccine administered; next due date set'),
    VisitTemplate('Itching / skin', 'Itching, scratching and hair loss',
        'Flea allergy dermatitis', 'Topical spot-on; antihistamine 7 days'),
    VisitTemplate('Vomiting', 'Vomiting since yesterday, otherwise alert',
        'Mild gastritis', 'Bland diet 3 days; antiemetic'),
    VisitTemplate('Diarrhoea', 'Loose stools for 2 days',
        'Non-specific enteritis', 'Probiotic and bland diet; recheck if persists'),
    VisitTemplate('Lameness', 'Limping on one limb',
        'Soft tissue strain', 'Rest 10 days; NSAID course'),
    VisitTemplate('Ear problem', 'Head shaking, ear odour and scratching',
        'Otitis externa', 'Ear flush; antibiotic drops'),
    VisitTemplate('Eye problem', 'Red, watery eye',
        'Conjunctivitis', 'Antibiotic eye drops 5 days'),
    VisitTemplate('Tick fever suspected', 'Lethargic, not eating, fever',
        'Suspected tick-borne infection', 'Bloodwork ordered; doxycycline started'),
    VisitTemplate('Wound', 'Wound noticed by owner',
        'Superficial laceration', 'Cleaned and dressed; antibiotic cover'),
    VisitTemplate('Deworming visit', 'Presented for routine deworming',
        'No abnormality detected', 'Dewormer given; next due date set'),
    VisitTemplate('Dental', 'Bad breath and reluctance to chew',
        'Dental tartar with gingivitis', 'Scaling advised; dental diet'),
  ];
}

/// Drug names offered as autocomplete on the medication form, so staff stop
/// retyping "Amoxicillin-Clavulanate". Free text still wins — typing anything
/// not on this list is allowed and saved as-is.
class DrugNames {
  static const all = <String>[
    'Amoxicillin-Clavulanate',
    'Amoxicillin',
    'Apoquel (oclacitinib)',
    'Azithromycin',
    'Bravecto (fluralaner)',
    'Carprofen',
    'Cefpodoxime',
    'Cerenia (maropitant)',
    'Ciprofloxacin',
    'Clindamycin',
    'Deworming syrup (pyrantel)',
    'Dexamethasone',
    'Doxycycline',
    'Enrofloxacin',
    'Famotidine',
    'Fenbendazole (Panacur)',
    'Gabapentin',
    'Heartgard Plus (ivermectin)',
    'Itraconazole',
    'Ketoconazole',
    'Meloxicam',
    'Metoclopramide',
    'Metronidazole',
    'Milbemycin',
    'Nexgard (afoxolaner)',
    'Omeprazole',
    'Ondansetron',
    'Prednisolone',
    'Praziquantel',
    'Ranitidine',
    'Silymarin (liver support)',
    'Sucralfate',
    'Tramadol',
    'Vitamin B complex',
  ];

  /// Case-insensitive contains match, capped so the dropdown stays usable.
  static Iterable<String> matching(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return all.where((d) => d.toLowerCase().contains(q)).take(8);
  }
}
