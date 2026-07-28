/**
 * One-time seed script — bootstraps a clinic, a staff login, and the staff
 * registry doc that the security rules use to identify vet-panel users.
 *
 * Run from the functions/ directory with a service account:
 *   export GOOGLE_APPLICATION_CREDENTIALS=./serviceAccountKey.json
 *   STAFF_EMAIL=clinic@yourclinic.com STAFF_PASSWORD=YourStrongPass npm run seed
 */
const { initializeApp, applicationDefault } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");
const { getFirestore, FieldValue } = require("firebase-admin/firestore");

initializeApp({ credential: applicationDefault() });
const auth = getAuth();
const db = getFirestore();

const EMAIL = process.env.STAFF_EMAIL || "clinic@example.com";
const PASSWORD = process.env.STAFF_PASSWORD || "changeme123";
const CLINIC_ID = "clinic_main";

async function main() {
  // 1. Staff auth user (create or reuse).
  let user;
  try {
    user = await auth.getUserByEmail(EMAIL);
    console.log("Reusing existing staff user:", EMAIL);
  } catch (_) {
    user = await auth.createUser({ email: EMAIL, password: PASSWORD });
    console.log("Created staff user:", EMAIL);
  }
  const uid = user.uid;

  // 2. Clinic.
  await db
    .collection("clinics")
    .doc(CLINIC_ID)
    .set(
      { name: "Main Clinic", address: "", phone: "" },
      { merge: true }
    );

  // 3. Staff registry (rules check existence of staff/{uid}).
  await db
    .collection("staff")
    .doc(uid)
    .set(
      { role: "staff", createdAt: FieldValue.serverTimestamp() },
      { merge: true }
    );

  // 4. Vet profile.
  await db
    .collection("vets")
    .doc(uid)
    .set({ name: "Clinic Staff", clinicId: CLINIC_ID }, { merge: true });

  console.log("\nSeed complete.");
  console.log("Vet panel login →", EMAIL, "/", PASSWORD);
  console.log("Staff UID →", uid);
}

main()
  .then(() => process.exit(0))
  .catch((e) => {
    console.error(e);
    process.exit(1);
  });
