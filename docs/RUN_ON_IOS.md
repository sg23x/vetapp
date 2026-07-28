# Run on your iPhone + wire up all cloud facilities

A copy-paste runbook. Each step is tagged:

- **[done]** — already applied in this repo.
- **[me]** — tooling I installed on this Mac for you.
- **🔑 [you]** — needs *your* Google / Apple account or *your* device; I can't do these.

> **The two hard blockers only you can clear:** install **Xcode** (App Store, ~15 GB) and plug your **iPhone** into this Mac. Everything else is ready or scripted below.

---

## TL;DR fast path (once Xcode is installed)

```bash
cd ~/Desktop/projects/vetapp
firebase login                       # 🔑 your Google account
flutterfire configure                # 🔑 pick/create your Firebase project
npm install --prefix functions
firebase deploy --only firestore:rules,firestore:indexes,storage,functions
# seed a clinic + vet login (needs a service-account key, see step 6)
open ios/Runner.xcworkspace          # set Signing Team once (🔑 your Apple ID)
flutter run -d iphone                # 🔑 iPhone plugged in + Developer Mode on
```

Everything below is the same, in detail, with the push-notification extras.

---

## 0. Toolchain

| Tool | Status |
|------|--------|
| Flutter 3.44 | **[done]** installed at `~/development/flutter` |
| Firebase CLI | **[me]** installing (`firebase-tools`) |
| FlutterFire CLI | **[me]** installing (`flutterfire_cli`) |
| CocoaPods | **[me]** installing (`brew install cocoapods`) |
| **Xcode (full)** | 🔑 **[you]** — App Store → “Xcode”. Only Command Line Tools are present now. |

After Xcode finishes installing, run once:

```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
sudo xcodebuild -runFirstLaunch
sudo xcodebuild -license accept
flutter doctor            # iOS row should go green
```

Add the new CLIs to your PATH (or restart the terminal):

```bash
export PATH="$HOME/development/flutter/bin:$HOME/.pub-cache/bin:$PATH"
```

---

## 1. 🔑 Firebase project + every cloud facility

### 1a. Log in and create the project

```bash
firebase login
```

Create the project in the **console** (clearer for toggling products): <https://console.firebase.google.com> → *Add project*. **Enable Google Analytics** when prompted (that's the Analytics facility, spec §8).

### 1b. Turn on each product (Firebase console)

| Facility | Where | What to do |
|----------|-------|-----------|
| **Auth** | Build → Authentication → Get started | Enable **Phone** and **Email/Password** |
| **Firestore** | Build → Firestore Database → Create | Start in **production mode**, pick a region |
| **Storage** | Build → Storage → Get started | Accept default bucket |
| **Cloud Messaging** | Auto-enabled | (APNs key added in step 5) |
| **Analytics** | Enabled at creation | Nothing extra |

### 1c. Upgrade to Blaze (required for Cloud Functions)

Console → ⚙ → *Usage and billing* → **Blaze (pay-as-you-go)**. The reminder engine (`dailyReminders`, a scheduled 2nd-gen function) and the callable `getPublicPetCard` **will not deploy on the free Spark plan**. Free monthly quota is generous; set a budget alert.

### 1d. Wire the apps into the code

```bash
cd ~/Desktop/projects/vetapp
flutterfire configure
```

Select your project, then select **iOS, Android, web**. This:
- overwrites `lib/firebase_options.dart` with real config,
- writes `ios/Runner/GoogleService-Info.plist` (git-ignored) and registers it with the Xcode target,
- writes `android/app/google-services.json`.

Point the CLI at the project too:

```bash
firebase use <your-project-id>      # or edit .firebaserc
```

### 1e. Deploy rules, indexes, and functions

```bash
npm install --prefix functions
firebase deploy --only firestore:rules,firestore:indexes,storage,functions
```

### 1f. Seed a clinic + a vet login

Console → ⚙ → *Service accounts* → **Generate new private key** → save as `functions/serviceAccountKey.json` (git-ignored).

```bash
cd functions
export GOOGLE_APPLICATION_CREDENTIALS=./serviceAccountKey.json
STAFF_EMAIL=clinic@yourclinic.com STAFF_PASSWORD=YourStrongPass npm run seed
cd ..
```

Prints the vet-panel login and creates the `staff/{uid}` doc the security rules key off.

### 1g. (Optional) Host the vet panel + public Pet ID card

```bash
flutter build web
firebase deploy --only hosting
```

Then set `publicCardBaseUrl` in `lib/core/constants/app_copy.dart` to `https://<your-project>.web.app/id` so the QR/share link resolves.

---

## 2. Owner-side login without real SMS (recommended for testing)

Firebase console → Authentication → Sign-in method → **Phone** → *Phone numbers for testing* → add e.g. `+91 99999 99999` with code `123456`. Use that number/code in the app — no real SMS, no cost.

---

## 3. iOS config

- **[done]** iOS deployment target raised to **15.0** (Firebase iOS SDK 12.x requires it).
- **[done]** `Info.plist` now has camera + photo-library permission strings (image/report upload) and the `remote-notification` background mode.

**🔑 [you] Phone-auth URL scheme** — after `flutterfire configure`:
1. Open `ios/Runner/GoogleService-Info.plist`, copy the **`REVERSED_CLIENT_ID`** value.
2. In Xcode: *Runner* target → **Info** → **URL Types** → **+** → paste it into **URL Schemes**.
   (Without this, phone-auth verification can't redirect back into the app.)

**🔑 [you] Signing** — Xcode → *Runner* target → **Signing & Capabilities** → tick **Automatically manage signing** → choose your **Team** (your Apple ID). If bundle id `com.soumyagupta.petapp` is taken, change it here and re-run `flutterfire configure`.

Install pods (or let `flutter run` do it):

```bash
cd ios && pod install && cd ..
```

If pods complain about the deployment target, set the first line of `ios/Podfile` to `platform :ios, '15.0'` and re-run `pod install`.

---

## 4. Run it on your iPhone 🔑 [you]

1. **iPhone:** Settings → Privacy & Security → **Developer Mode → On** (iOS 16+), then reboot.
2. Plug the iPhone into this Mac, unlock it, tap **Trust**.
3. Confirm it's seen:
   ```bash
   flutter devices          # your iPhone should now be listed
   flutter run -d iphone    # or use the device id from the list
   ```
   Or open `ios/Runner.xcworkspace` in Xcode and press **Run**.
4. First launch: on the iPhone, Settings → General → **VPN & Device Management** → trust your developer certificate.

You'll land on the **owner app** (phone login). For the **vet panel**, run the same codebase in a browser: `flutter run -d chrome` and use the seeded staff email/password.

---

## 5. Push notifications (reminders) — needs a **paid** Apple Developer account 🔑 [you]

Free Apple ID runs the app fine but **can't** do APNs push. For reminders (spec §7.1):

1. [developer.apple.com](https://developer.apple.com) → Certificates, IDs & Profiles → **Keys** → **+** → enable **Apple Push Notifications service (APNs)** → download the **`.p8`**. Note the **Key ID** and your **Team ID**.
2. Firebase console → ⚙ → Project settings → **Cloud Messaging** → *Apple app configuration* → **Upload** the `.p8` (with Key ID + Team ID).
3. Xcode → *Runner* → **Signing & Capabilities** → **+ Capability** → add **Push Notifications** and **Background Modes** (tick *Remote notifications*).
4. Test on a **real device** (APNs token registration is unreliable on simulators). The daily function runs at 08:00; to test immediately, temporarily set a near-future `nextDueDate`/`nextDoseAt` or invoke the function from the console.

---

## What "everything working" looks like

| Facility | How to confirm |
|----------|----------------|
| Auth (phone) | Log in on the iPhone with the test number |
| Firestore | Add a pet → it appears in the console's Firestore |
| Storage | Upload a pet photo / report → shows under Storage |
| Functions | `firebase functions:log` shows deploys; open a `/id/<shareId>` link |
| FCM | Reminder push arrives on the device (paid account) |
| Analytics | Console → Analytics → DebugView shows `app_open`, `pet_added`, … |

---

### Recap of who does what

- **I did:** all app code, iOS deployment target + Info.plist, and installed firebase-tools / flutterfire / cocoapods on this Mac.
- **You must do (account/hardware-gated):** install Xcode, create the Firebase project + `flutterfire configure`, set the signing Team, add the phone-auth URL scheme, plug in the iPhone + Developer Mode, and (for push) the paid-account APNs key.
