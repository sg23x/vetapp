# Pet Health App

A clinic-fed pet health-record app, built per the v1 build spec.

**One backend, two surfaces (always in sync):**
- **Owner app** — Android + iOS (Flutter). Read-only clinical data, reminders, Digital Pet ID.
- **Vet panel** — responsive web (same Flutter codebase). Full write access for clinic staff.
- **Backend** — Firebase (Auth, Firestore, Storage, Cloud Messaging, Analytics) + Cloud Functions.

The owner never enters clinical data — the clinic does. Owners view it, get reminders, and share a Digital Pet ID.

> iOS was added on top of the spec's Android-first scope. Because this is one Flutter codebase, iOS ships from the same source (build it on a Mac with Xcode).

---

## Tech stack

| Layer | Choice |
|------|--------|
| App | Flutter (Dart) — `com.soumyagupta.petapp` on Android/iOS |
| State / nav | `provider` + `go_router` (role-based redirect) |
| Backend | Firebase: Auth (Phone OTP + Email/Password), Firestore, Storage, FCM, Analytics |
| Functions | Node 20 (Firebase Functions v2) |
| PDF / QR / charts | `pdf` + `printing`, `qr_flutter`, `fl_chart` |

## Repo layout

```
lib/
  main.dart                 app entry, Firebase init, emulator wiring
  app.dart                  providers + go_router (owner / vet / public redirect)
  firebase_options.dart     PLACEHOLDER — regenerate with flutterfire configure
  core/
    models/                 Firestore-mapped data models
    services/               auth, firestore, storage, analytics, notifications, cache
    state/                  AuthController (drives routing)
    constants/              vaccine presets, analytics events, compliance copy
    utils/                  date + schedule helpers
    routing/  theme/
  features/
    auth/  owner/  vet/  pet_id/  reports/  reminders/  health/
  shared/                   reusable widgets + helpers
functions/                  Cloud Functions (reminders, public card, seed script)
firestore.rules  storage.rules  firestore.indexes.json  firebase.json
```

## What's built (mapped to the spec)

- **Owner:** phone/OTP login (5.1), DPDP consent (5.2), pet list (5.3), add/edit pet + photo (5.4), dashboard (5.5), read-only health record — vaccinations/deworming/medications/visits/reports/weight (5.6), upload old report (5.7), Digital Pet ID + QR + offline cache (5.8), PDF export (5.9), reminders list (5.10), settings (5.11).
- **Vet panel:** staff login (6.1), pet search by name/phone (6.2), pet record (6.3), add visit (6.4), add vaccination with preset auto-fill (6.5), add deworming with age-based auto-fill (6.6), add medication with computed schedule (6.7), upload report (6.8).
- **Core logic:** reminder engine Cloud Function (7.1), offline Pet ID (7.2), on-demand PDF (7.3), public shareable card via Cloud Function (7.4).
- **Analytics:** all 10 events from section 8 instrumented.
- **Security rules:** clinic-writes / owner-reads-own model (section 9).

---

## Prerequisites

- **Flutter** 3.44+ (`flutter --version`)
- **Firebase CLI** — `npm i -g firebase-tools`
- **FlutterFire CLI** — `dart pub global activate flutterfire_cli`
- For Android builds: Android Studio / Android SDK
- For iOS builds: a Mac with **Xcode** + **CocoaPods** (`sudo gem install cocoapods`)

## First-time setup (Firebase from zero)

1. **Create a Firebase project** at <https://console.firebase.google.com>.
2. **Enable services** in the console:
   - Authentication → Sign-in methods → **Phone** and **Email/Password**
   - **Firestore Database** (production mode)
   - **Storage**
   - **Cloud Messaging** (for iOS, upload an APNs key under Project settings → Cloud Messaging)
3. **Wire the apps** (overwrites `lib/firebase_options.dart` + adds native config):
   ```bash
   flutterfire configure --project=<your-project-id>
   ```
4. **Point `.firebaserc`** at your project id (replace `REPLACE_WITH_YOUR_FIREBASE_PROJECT_ID`).
5. **Deploy rules, indexes, and functions:**
   ```bash
   npm install --prefix functions
   firebase deploy --only firestore:rules,firestore:indexes,storage,functions
   ```
6. **Seed a clinic + staff login** (needs a service-account key from Project settings → Service accounts):
   ```bash
   cd functions
   export GOOGLE_APPLICATION_CREDENTIALS=./serviceAccountKey.json
   STAFF_EMAIL=clinic@yourclinic.com STAFF_PASSWORD=YourStrongPass npm run seed
   ```
   This creates the staff auth user and the `staff/{uid}` doc the security rules use to grant vet-panel access.
7. **Replace the placeholder URLs** in `lib/core/constants/app_copy.dart`:
   `privacyPolicyUrl`, `termsUrl`, and `publicCardBaseUrl` (set to `https://<your-project>.web.app/id`).

## Running

```bash
flutter run -d chrome     # vet panel + owner app in the browser (dev)
flutter run -d android    # owner app on an Android device/emulator
flutter run -d ios        # owner app on iOS (Mac + Xcode)
```

- **Owner** signs in with a phone number → lands on the pet list.
- **Staff** taps “Clinic staff? Log in here” and uses the seeded email/password → lands on the vet panel.

### Local emulators (optional)

```bash
firebase emulators:start
flutter run -d chrome --dart-define=USE_EMULATOR=true
```

### Deploy the web build (vet panel + public card hosting)

```bash
flutter build web
firebase deploy --only hosting
```
The public Pet ID link (`/id/<shareId>`) is served by this hosted web build.

---

## Notes & known MVP limitations

- `firebase_options.dart` ships as a **placeholder** — the app compiles but won't connect until you run `flutterfire configure`.
- Vet search filters client-side (fine for a single clinic; add a search index for scale).
- Push reminders run once daily (08:00). Intra-day BID/TID meds collapse to one daily reminder.
- The Digital Pet ID is deliberately labeled a **“health record / card,” never a “certificate”** (spec 10). Keep this wording in all copy.

## Pre-launch checklist (spec 12)

- [ ] `flutterfire configure` run; rules + indexes + functions deployed
- [ ] Privacy Policy + Terms hosted; URLs set in `app_copy.dart`
- [ ] Play Store + App Store Data Safety / privacy forms completed
- [ ] Analytics events verified firing
- [ ] Vaccine/deworming auto-fill checked with the clinic
- [ ] Push notifications tested end-to-end (schedule → delivery → deep link)
- [ ] Offline Pet ID tested (airplane mode)
- [ ] PDF export tested on a real device

## Verification status

`flutter analyze` → 0 issues · `flutter test` → 8/8 pass · `flutter build web` → succeeds · Cloud Functions syntax + deps verified. Native Android/iOS binaries build on your machine (Android SDK / Xcode required).
