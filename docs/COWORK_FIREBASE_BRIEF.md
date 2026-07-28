# Agent brief — wire up Firebase for the Pet Health App

**Audience:** an AI coding agent (e.g. Claude) working in this repo on the owner's Mac.
**Objective:** stand up a **real** Firebase backend and connect the app to it, so all cloud facilities (Auth, Firestore, Storage, Cloud Messaging, Analytics, Functions, Hosting) are live — replacing the local demo/emulator config.
**Hand this whole file to the agent.**

---

## 0. Repo context (read before acting)

- **App:** one Flutter codebase = owner mobile app (Android/iOS, phone-OTP login) **+** vet panel (responsive web, email/password login). Backend = Firebase + Node Cloud Functions.
- **Bundle id / app id:** `com.soumyagupta.petapp`.
- **Already done (do NOT redo):** all app code (compiles, `flutter analyze` clean, tests pass, web build works); Cloud Functions in `functions/`; `firestore.rules`, `firestore.indexes.json`, `storage.rules`, `firebase.json`; iOS config (deployment target 15, `Info.plist` permissions); CLIs installed (`firebase`, `flutterfire`, `pod`); Java 21.
- **Placeholder to replace:** `lib/firebase_options.dart` currently holds **DEMO/emulator** values (`projectId: demo-petapp`). `flutterfire configure` overwrites it — that is expected and correct.
- **Key files:** `firebase.json`, `functions/seed.js`, `lib/core/constants/app_copy.dart` (has 3 URLs to set), `.firebaserc`.

## 1. Division of labour — what YOU (agent) can and cannot do

**You CANNOT do these — STOP and have the human do them:**
- `firebase login` — opens a browser to authenticate the human's Google account.
- Create the Firebase project and **enable the Blaze billing plan** (required for Functions).
- Toggle Auth providers / create Firestore & Storage in the console.
- Download the service-account key.
- Anything Apple (signing, APNs) — out of scope here; see `docs/RUN_ON_IOS.md`.

**You SHOULD do these yourself** once the human has logged in and created the project:
- `flutterfire configure`, `firebase deploy`, run the seed script, edit `app_copy.dart`, and run the verifications.

> When you hit a human step, print a short, exact instruction and wait. Do not fabricate credentials or attempt to bypass login.

## 2. Preconditions (verify, then proceed)

```bash
export PATH="$HOME/development/flutter/bin:$HOME/.pub-cache/bin:$PATH"
flutter --version && firebase --version && flutterfire --version && node --version
```
All four must print versions. If `flutterfire` is missing: `dart pub global activate flutterfire_cli`.

## 3. Steps

### A. 🙋 HUMAN: log in
Tell the human to run and complete:
```bash
firebase login
```
Wait for confirmation before continuing.

### B. 🙋 HUMAN: create project + enable products + billing
Ask the human to, in <https://console.firebase.google.com>:
1. Create a project (note the **project id**). Enable **Google Analytics**.
2. **Authentication** → Get started → enable **Phone** and **Email/Password**.
3. **Firestore Database** → Create (production mode, choose region).
4. **Storage** → Get started (default bucket).
5. ⚙ → Usage and billing → upgrade to **Blaze** (Functions won't deploy without it).
Ask them to paste back the **project id**.

### C. YOU: wire the apps into the code
```bash
cd <repo root>
flutterfire configure --project=<PROJECT_ID> --platforms=ios,android,web --yes
```
This overwrites `lib/firebase_options.dart` with real values and writes `ios/Runner/GoogleService-Info.plist` + `android/app/google-services.json` (both git-ignored). Then:
```bash
firebase use <PROJECT_ID>          # or edit .firebaserc
```

### D. YOU: deploy rules, indexes, functions
```bash
npm install --prefix functions
firebase deploy --only firestore:rules,firestore:indexes,storage,functions
```
If the deploy reports the project is not on Blaze, return to step B.5.

### E. Seed a clinic + vet login
🙋 HUMAN: console → ⚙ → Service accounts → **Generate new private key** → save as `functions/serviceAccountKey.json`.
Then YOU:
```bash
cd functions
export GOOGLE_APPLICATION_CREDENTIALS=./serviceAccountKey.json
STAFF_EMAIL=clinic@yourclinic.com STAFF_PASSWORD='<ask human for a password>' npm run seed
cd ..
```
Report the printed vet-panel login back to the human.

### F. YOU: set the real URLs
Edit `lib/core/constants/app_copy.dart`:
- `privacyPolicyUrl`, `termsUrl` → the human's hosted legal pages.
- `publicCardBaseUrl` → `https://<PROJECT_ID>.web.app/id`.

### G. (Optional) YOU: host web (vet panel + public Pet ID card)
```bash
flutter build web
firebase deploy --only hosting
```

### H. Testing without real SMS (recommended)
🙋 HUMAN: Authentication → Sign-in method → Phone → *Phone numbers for testing* → add e.g. `+91 99999 99999` / `123456`.

## 4. Verify each cloud facility

```bash
firebase deploy --only functions      # should list getPublicPetCard, dailyReminders, onMedicationCreated
firebase functions:log                # confirm deploys
flutter run -d chrome                  # owner app + (staff login) vet panel against the REAL backend
```
- **Auth:** log in with the test phone number.
- **Firestore/Storage:** add a pet with a photo → appears in the console.
- **Functions:** open a `/id/<shareId>` link (from a pet's Digital ID) → card loads via `getPublicPetCard`.
- **Analytics:** console → Analytics → DebugView shows `app_open`, `pet_added`, …

## 5. Gotchas
- **Blaze plan is mandatory** for the scheduled/callable functions.
- `flutterfire configure` overwriting `firebase_options.dart` is expected (it currently holds demo values).
- Never commit `functions/serviceAccountKey.json`, `GoogleService-Info.plist`, or `google-services.json` (already git-ignored).
- iOS phone-auth needs a URL scheme + APNs — that's in `docs/RUN_ON_IOS.md`, not this brief.

## 6. Do NOT
- Refactor or "improve" the app source — it is complete and verified. Only touch config/wiring and the 3 URLs in `app_copy.dart`.
- Change the Firestore data model or security-rules logic without asking the human.
