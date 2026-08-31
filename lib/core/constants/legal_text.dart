/// DRAFT legal copy for the Privacy Policy and Terms of Service.
///
/// ⚠️ NOT LAWYER-REVIEWED. This is written to the shape India's Digital
/// Personal Data Protection Act, 2023 expects — notice, purpose, retention,
/// rights, grievance contact — so that a lawyer has something concrete to
/// correct rather than a blank page. It is not legal advice and must not ship
/// to the public as-is.
///
/// When your lawyer returns the final wording:
///   1. replace the sections below,
///   2. set [LegalText.reviewed] to true, which removes the draft banner,
///   3. update [LegalText.lastUpdated].
library;

class LegalSection {
  final String heading;
  final String body;
  const LegalSection(this.heading, this.body);
}

class LegalText {
  /// Flip to true only once a lawyer has signed off the wording below.
  static const bool reviewed = false;

  static const String lastUpdated = '1 September 2026';

  static const List<LegalSection> privacy = [
    LegalSection(
      'Who we are',
      'This app is operated by Vet Remedies India. When your veterinary clinic '
          'enters your pet’s records here, we handle that information on their '
          'behalf. Your clinic decides what goes into your pet’s record; we '
          'provide the software that stores and shows it to you.',
    ),
    LegalSection(
      'What we collect',
      'Your phone number, used to sign you in.\n\n'
          'Your name and area, if you choose to give them.\n\n'
          'Your pets’ details: name, species, breed, sex, date of birth, photo, '
          'microchip and rabies tag numbers, and weight over time.\n\n'
          'Your pets’ clinical records as entered by your clinic: vaccinations, '
          'deworming, medications, visits and uploaded reports.\n\n'
          'Appointments and teleconsultation notes.\n\n'
          'Basic usage information — which screens are opened and which '
          'reminders are tapped — so we can find what is confusing and fix it.',
    ),
    LegalSection(
      'Why we collect it',
      'To show you your pet’s health record, to remind you when a vaccination, '
          'deworming or medicine dose is due, to let you share a Digital Pet ID '
          'when a kennel or another vet asks for proof of vaccination, and to '
          'let you request appointments with your clinic. We do not sell your '
          'information, and we do not use it for advertising.',
    ),
    LegalSection(
      'Your consent',
      'We ask for your consent before storing any of this, and you gave it on '
          'the screen you saw when you first signed in. You may withdraw it at '
          'any time by contacting your clinic or writing to us at the address '
          'below. Withdrawing consent means we stop processing your data and '
          'delete it, except where a clinic must keep a clinical record to meet '
          'its own professional obligations.',
    ),
    LegalSection(
      'Who can see your data',
      'You can see your own pets and nobody else’s.\n\n'
          'Your clinic’s staff can see the pets they treat. A different clinic '
          'using this app cannot see your pets or your contact details.\n\n'
          'Anyone you give a Digital Pet ID link to can see that one card — your '
          'pet’s name, species, breed, and rabies status. They cannot see your '
          'phone number, your other pets, or any clinical notes. Only share the '
          'link with people you intend to show it to.\n\n'
          'A platform administrator can see a log of changes made in the app, '
          'which we keep so that mistakes and misuse can be traced.',
    ),
    LegalSection(
      'Where it is stored, and for how long',
      'Your data is stored using Google Firebase. We keep your pet’s records '
          'for as long as you use the service. If you ask us to delete your '
          'account, we remove your personal data within 30 days, except where '
          'we are required to keep something by law.',
    ),
    LegalSection(
      'Your rights',
      'Under the Digital Personal Data Protection Act, 2023 you may ask us for '
          'a copy of the data we hold about you, ask us to correct anything '
          'wrong, ask us to delete it, and nominate someone to exercise these '
          'rights if you are unable to. Write to the grievance contact below '
          'and we will respond within 30 days.',
    ),
    LegalSection(
      'Children and animals',
      'This service is for adults. The health records here are about animals, '
          'not people, apart from the owner contact details described above.',
    ),
    LegalSection(
      'Changes to this policy',
      'If we change how we handle your data, we will update this page and show '
          'you a notice in the app before the change takes effect.',
    ),
  ];

  static const List<LegalSection> terms = [
    LegalSection(
      'What this service is',
      'A record-keeping and reminder tool. Your veterinary clinic enters your '
          'pet’s clinical information; you can view it, receive reminders, and '
          'share a Digital Pet ID.',
    ),
    LegalSection(
      'What this service is not',
      'It is not veterinary advice, and it is not a substitute for seeing a '
          'vet. Reminders are a convenience, not a clinical instruction — if '
          'your pet is unwell, contact your clinic. The Digital Pet ID is a '
          'health record, not an official government-issued certificate, and we '
          'do not represent it as one.',
    ),
    LegalSection(
      'Records you add yourself',
      'You may record a vaccination, deworming or medication your pet received '
          'elsewhere. Anything you enter is marked as self-reported and '
          'unverified until your clinic confirms it. Unverified entries do not '
          'appear on the Digital Pet ID and do not drive reminders. We are not '
          'responsible for the accuracy of information you enter yourself.',
    ),
    LegalSection(
      'Teleconsultations and second opinions',
      'Where your clinic offers a teleconsultation or a second-opinion review, '
          'that professional relationship is between you and the veterinarian '
          'concerned. We provide the scheduling and record-keeping around it. '
          'A second opinion is an additional professional view, not a '
          'replacement for your treating vet’s diagnosis.',
    ),
    LegalSection(
      'Your account',
      'Keep your phone number and device secure; anyone with access to them can '
          'see your pets’ records. Tell your clinic immediately if you think '
          'someone else has access to your account.',
    ),
    LegalSection(
      'Availability',
      'We aim to keep the service running, but we do not guarantee it will '
          'always be available. Reminders depend on your device, your network '
          'and your notification settings, and may not always arrive. Do not '
          'rely on this app as your only way of tracking a critical medication.',
    ),
    LegalSection(
      'Fees',
      'Where a fee applies — for example a teleconsultation or a second-opinion '
          'review — the amount is shown to you before you confirm. Refunds are '
          'handled by the clinic providing the service.',
    ),
    LegalSection(
      'Ending your use of the service',
      'You may stop using the app and ask for your data to be deleted at any '
          'time. We may suspend an account that is being used to misuse the '
          'service or another person’s data.',
    ),
    LegalSection(
      'Governing law',
      'These terms are governed by the laws of India, and the courts of Haryana '
          'have jurisdiction over any dispute.',
    ),
  ];
}
