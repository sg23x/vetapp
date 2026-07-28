/// User-facing copy with legal/compliance sensitivity baked in.
///
/// IMPORTANT (spec section 10): the Digital Pet ID / vaccination card must be
/// labeled a "record" or "card" — never an official "certificate", since it is
/// not issued by a government-authorised body.
class AppCopy {
  static const appName = 'Pet Health';

  // Digital Pet ID
  static const petIdTitle = 'Pet Health Card';
  static const petIdSubtitle = 'Vaccination Record';
  static const petIdDisclaimer =
      'This is a pet health record, not an official government-issued certificate.';

  // DPDP consent (spec 5.2)
  static const consentTitle = 'Your privacy matters';
  static const consentBody =
      'We store your phone number, your pets’ details and photos, and the '
      'health records your clinic enters — so you can view them and get reminders '
      'when vaccinations or medications are due. We process this data under India’s '
      'Digital Personal Data Protection Act (DPDP). You can request deletion at any '
      'time by contacting your clinic.';
  static const consentAgree = 'I Agree';

  // Hosted legal pages — replace before Play Store / App Store submission.
  static const privacyPolicyUrl = 'https://example.com/privacy';
  static const termsUrl = 'https://example.com/terms';

  // Public share link base (the shareId is appended). Served by the Flutter
  // web app on Firebase Hosting (route /id/:shareId).
  static const publicCardBaseUrl = 'https://vetapp-21c6d.web.app/id';
}

/// Dropdown option lists used across owner + vet forms.
class FormOptions {
  static const species = ['Dog', 'Cat', 'Other'];
  static const sexes = ['Male', 'Female'];
  static const medicationFrequencies = [
    'Once daily',
    'BID',
    'TID',
    'Weekly',
    'Monthly',
  ];
  static const reportTypes = ['Bloodwork', 'X-ray', 'Other'];
}
