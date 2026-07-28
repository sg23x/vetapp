/**
 * Seeds the LOCAL Firebase Emulators (NO credentials needed).
 * Emulators must be running. From the functions/ directory:
 *   FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 \
 *   FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 \
 *   GCLOUD_PROJECT=demo-petapp node seed.emulator.js
 */
const { initializeApp } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");
const {
  getFirestore,
  FieldValue,
  Timestamp,
} = require("firebase-admin/firestore");

initializeApp({ projectId: process.env.GCLOUD_PROJECT || "demo-petapp" });
const auth = getAuth();
const db = getFirestore();

async function ensureUser(props) {
  try {
    return await auth.getUser(props.uid);
  } catch (_) {
    return await auth.createUser(props);
  }
}

async function main() {
  // --- Clinic staff (vet panel: email/password) ---
  const staff = await ensureUser({
    uid: "staff-demo",
    email: "clinic@example.com",
    password: "changeme123",
  });
  await db
    .collection("clinics")
    .doc("clinic_main")
    .set({ name: "Main Clinic", address: "", phone: "" }, { merge: true });
  await db
    .collection("staff")
    .doc(staff.uid)
    .set(
      { role: "staff", createdAt: FieldValue.serverTimestamp() },
      { merge: true }
    );
  await db
    .collection("vets")
    .doc(staff.uid)
    .set({ name: "Clinic Staff", clinicId: "clinic_main" }, { merge: true });

  // --- Demo owner (phone login: +91 99999 99999) + one pet ---
  const owner = await ensureUser({
    uid: "owner-demo",
    phoneNumber: "+919999999999",
  });
  await db
    .collection("owners")
    .doc(owner.uid)
    .set(
      {
        name: "Demo Owner",
        phone: "+919999999999",
        area: "Bengaluru",
        consentGivenAt: null,
        fcmToken: null,
        createdAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );

  await db
    .collection("pets")
    .doc("pet-demo")
    .set(
      {
        ownerId: owner.uid,
        name: "Bruno",
        species: "Dog",
        breed: "Labrador",
        sex: "Male",
        dob: Timestamp.fromDate(new Date("2022-03-01")),
        photoUrl: null,
        microchipNumber: "985112000123456",
        rabiesTagNumber: "RB-4471",
        shareId: "demoShare123",
        weightLog: [
          { date: Timestamp.fromDate(new Date("2024-01-01")), weightKg: 24.5 },
          { date: Timestamp.fromDate(new Date("2024-06-01")), weightKg: 26.0 },
        ],
        createdAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );

  await db
    .collection("vaccinations")
    .doc("vacc-demo")
    .set(
      {
        petId: "pet-demo",
        vaccineType: "Rabies",
        dateGiven: Timestamp.fromDate(new Date("2025-07-01")),
        nextDueDate: Timestamp.fromDate(new Date("2026-07-01")),
        vetId: staff.uid,
      },
      { merge: true }
    );

  // Public share-card mirror (unauthenticated read via shareId link/QR).
  // Dates are ISO strings — the app parses this with PetCardData.fromJson.
  await db
    .collection("publicCards")
    .doc("demoShare123")
    .set(
      {
        petId: "pet-demo",
        name: "Bruno",
        species: "Dog",
        breed: "Labrador",
        dob: new Date("2022-03-01").toISOString(),
        photoUrl: null,
        microchip: "985112000123456",
        rabiesTag: "RB-4471",
        shareId: "demoShare123",
        rabiesValidTill: new Date("2026-07-01").toISOString(),
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );

  console.log("Emulator seeded.");
  console.log("Vet (web) login   → clinic@example.com / changeme123");
  console.log(
    "Owner (app) login → phone +91 99999 99999  (OTP shown in Emulator UI http://127.0.0.1:4000)"
  );
}

main()
  .then(() => process.exit(0))
  .catch((e) => {
    console.error(e);
    process.exit(1);
  });
