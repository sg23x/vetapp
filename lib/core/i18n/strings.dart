import 'package:flutter/widgets.dart';

/// Owner-facing translations.
///
/// Scope is deliberate: the OWNER app is translated, the vet panel is not.
/// Hindi widens owner reach beyond metros, which is the point; clinic staff
/// work in English clinical vocabulary all day and translating drug names or
/// diagnoses would make the vet panel worse, not better.
///
/// Deliberately a plain map rather than generated ARB files: the app has no
/// build-time codegen step today, and a map keeps translation a matter of
/// editing one readable file. If the surface grows past a few hundred strings,
/// move to flutter_localizations + ARB.
///
/// Clinical values entered by a vet (drug names, diagnoses, vaccine names) are
/// never translated — they are medical record content, not interface text.
class L {
  final Locale locale;
  const L(this.locale);

  static const supported = [Locale('en'), Locale('hi')];

  static const languageNames = {'en': 'English', 'hi': 'हिन्दी'};

  static L of(BuildContext context) =>
      Localizations.of<L>(context, L) ?? const L(Locale('en'));

  bool get isHindi => locale.languageCode == 'hi';

  String t(String key) {
    if (!isHindi) return _en[key] ?? key;
    return _hi[key] ?? _en[key] ?? key;
  }

  /// Interpolates a single {0} placeholder — enough for every string here.
  String tf(String key, String value) => t(key).replaceAll('{0}', value);

  static const _en = <String, String>{
    // shell / navigation
    'app.name': 'Pet Health',
    'nav.myPets': 'My Pets',
    'nav.reminders': 'Reminders',
    'nav.settings': 'Settings',
    'nav.appointments': 'Appointments',
    'action.retry': 'Try again',
    'action.cancel': 'Cancel',
    'action.save': 'Save',
    'action.close': 'Close',
    'action.share': 'Share',
    'action.logOut': 'Log out',

    // login
    'login.title': 'Sign in with your phone',
    'login.subtitle':
        'We’ll text you a 6-digit code. No password to remember.',
    'login.phoneLabel': 'Phone number',
    'login.continue': 'Continue',
    'login.staffLink': 'Clinic staff? Log in here',
    'otp.title': 'Enter the code',
    'otp.subtitle': 'We sent a 6-digit code to {0}',
    'otp.verify': 'Verify',
    'otp.resend': 'Send it again',

    // consent
    'consent.title': 'Your privacy matters',
    'consent.agree': 'I Agree',
    'consent.readPolicy': 'Read the privacy policy',

    // pets
    'pets.title': 'My Pets',
    'pets.empty': 'No pets yet. Add your first one.',
    'pets.add': 'Add a pet',
    'pet.age': 'Age',
    'pet.ageUnknown': 'Age unknown',
    'pet.breed': 'Breed',
    'pet.sex': 'Sex',
    'pet.male': 'Male',
    'pet.female': 'Female',
    'pet.dob': 'Date of birth',
    'pet.name': 'Name',
    'pet.species': 'Species',
    'pet.dog': 'Dog',
    'pet.cat': 'Cat',
    'pet.other': 'Other',
    'pet.caredForBy': 'Cared for by {0}',

    // health record
    'health.title': 'Health record',
    'health.vaccinations': 'Vaccinations',
    'health.deworming': 'Deworming',
    'health.medications': 'Medicines',
    'health.visits': 'Visits',
    'health.reports': 'Reports',
    'health.weight': 'Weight',
    'health.empty': 'Nothing recorded yet.',
    'health.downloadPdf': 'Download as PDF',
    'health.given': 'Given',
    'health.nextDue': 'Next due',
    'health.overdue': 'Overdue',
    'health.dueSoon': 'Due soon',
    'health.upToDate': 'Up to date',
    'health.unverified': 'Not yet confirmed by your clinic',

    // reminders
    'reminders.title': 'Reminders',
    'reminders.empty': 'Nothing due right now.',
    'reminders.book': 'Book an appointment',

    // pet id
    'petId.title': 'Pet Health Card',
    'petId.subtitle': 'Vaccination Record',
    'petId.share': 'Share this card',
    'petId.download': 'Save as image',
    'petId.scanHint': 'Scan to view this card',

    // appointments
    'appt.title': 'Appointments',
    'appt.book': 'Book an appointment',
    'appt.reason': 'Reason for the visit',
    'appt.inPerson': 'In person',
    'appt.teleconsult': 'Video call',
    'appt.requested': 'Requested',
    'appt.confirmed': 'Confirmed',
    'appt.completed': 'Completed',
    'appt.cancelled': 'Cancelled',
    'appt.empty': 'No appointments yet.',

    // settings
    'settings.title': 'Settings',
    'settings.language': 'Language',
    'settings.privacy': 'Privacy policy',
    'settings.terms': 'Terms of service',
    'settings.feedback': 'Report a problem or idea',
    'settings.profileNote':
        'Contact your clinic to change your name or phone number.',
  };

  static const _hi = <String, String>{
    'app.name': 'पेट हेल्थ',
    'nav.myPets': 'मेरे पालतू',
    'nav.reminders': 'याद दिलाने वाले',
    'nav.settings': 'सेटिंग्स',
    'nav.appointments': 'अपॉइंटमेंट',
    'action.retry': 'फिर कोशिश करें',
    'action.cancel': 'रद्द करें',
    'action.save': 'सेव करें',
    'action.close': 'बंद करें',
    'action.share': 'साझा करें',
    'action.logOut': 'लॉग आउट',

    'login.title': 'अपने फ़ोन से साइन इन करें',
    'login.subtitle':
        'हम आपको 6 अंकों का कोड भेजेंगे। कोई पासवर्ड याद रखने की ज़रूरत नहीं।',
    'login.phoneLabel': 'फ़ोन नंबर',
    'login.continue': 'आगे बढ़ें',
    'login.staffLink': 'क्लिनिक स्टाफ़? यहाँ लॉग इन करें',
    'otp.title': 'कोड दर्ज करें',
    'otp.subtitle': 'हमने {0} पर 6 अंकों का कोड भेजा है',
    'otp.verify': 'सत्यापित करें',
    'otp.resend': 'दोबारा भेजें',

    'consent.title': 'आपकी निजता ज़रूरी है',
    'consent.agree': 'मैं सहमत हूँ',
    'consent.readPolicy': 'गोपनीयता नीति पढ़ें',

    'pets.title': 'मेरे पालतू',
    'pets.empty': 'अभी कोई पालतू नहीं। पहला जोड़ें।',
    'pets.add': 'पालतू जोड़ें',
    'pet.age': 'उम्र',
    'pet.ageUnknown': 'उम्र अज्ञात',
    'pet.breed': 'नस्ल',
    'pet.sex': 'लिंग',
    'pet.male': 'नर',
    'pet.female': 'मादा',
    'pet.dob': 'जन्म तिथि',
    'pet.name': 'नाम',
    'pet.species': 'प्रजाति',
    'pet.dog': 'कुत्ता',
    'pet.cat': 'बिल्ली',
    'pet.other': 'अन्य',
    'pet.caredForBy': '{0} द्वारा देखभाल',

    'health.title': 'स्वास्थ्य रिकॉर्ड',
    'health.vaccinations': 'टीकाकरण',
    'health.deworming': 'कृमि मुक्ति',
    'health.medications': 'दवाइयाँ',
    'health.visits': 'विज़िट',
    'health.reports': 'रिपोर्ट',
    'health.weight': 'वज़न',
    'health.empty': 'अभी कुछ दर्ज नहीं है।',
    'health.downloadPdf': 'PDF डाउनलोड करें',
    'health.given': 'दिया गया',
    'health.nextDue': 'अगली बार',
    'health.overdue': 'समय बीत चुका',
    'health.dueSoon': 'जल्द ही देय',
    'health.upToDate': 'अद्यतन',
    'health.unverified': 'आपके क्लिनिक ने अभी पुष्टि नहीं की',

    'reminders.title': 'याद दिलाने वाले',
    'reminders.empty': 'अभी कुछ भी देय नहीं है।',
    'reminders.book': 'अपॉइंटमेंट बुक करें',

    'petId.title': 'पेट हेल्थ कार्ड',
    'petId.subtitle': 'टीकाकरण रिकॉर्ड',
    'petId.share': 'यह कार्ड साझा करें',
    'petId.download': 'इमेज सेव करें',
    'petId.scanHint': 'यह कार्ड देखने के लिए स्कैन करें',

    'appt.title': 'अपॉइंटमेंट',
    'appt.book': 'अपॉइंटमेंट बुक करें',
    'appt.reason': 'आने का कारण',
    'appt.inPerson': 'क्लिनिक में',
    'appt.teleconsult': 'वीडियो कॉल',
    'appt.requested': 'अनुरोध किया',
    'appt.confirmed': 'पुष्टि हुई',
    'appt.completed': 'पूरा हुआ',
    'appt.cancelled': 'रद्द',
    'appt.empty': 'अभी कोई अपॉइंटमेंट नहीं।',

    'settings.title': 'सेटिंग्स',
    'settings.language': 'भाषा',
    'settings.privacy': 'गोपनीयता नीति',
    'settings.terms': 'सेवा की शर्तें',
    'settings.feedback': 'समस्या या सुझाव बताएं',
    'settings.profileNote':
        'नाम या फ़ोन नंबर बदलने के लिए अपने क्लिनिक से संपर्क करें।',
  };
}

/// Makes [L] available through `Localizations.of`, and rebuilds the subtree
/// when the chosen language changes.
class LDelegate extends LocalizationsDelegate<L> {
  const LDelegate();

  @override
  bool isSupported(Locale locale) =>
      L.supported.any((l) => l.languageCode == locale.languageCode);

  @override
  Future<L> load(Locale locale) async => L(locale);

  @override
  bool shouldReload(LDelegate old) => false;
}
