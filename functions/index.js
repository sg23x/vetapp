/**
 * Cloud Functions for the Pet Health App (spec section 7).
 *  - getPublicPetCard: public read-only Pet ID card data (7.4)
 *  - dailyReminders:   scheduled push reminders for due items (7.1)
 *  - onMedicationCreated: fills computed nextDoseAt/active (6.7)
 */
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const { initializeApp } = require("firebase-admin/app");
const { getFirestore, Timestamp } = require("firebase-admin/firestore");
const { getMessaging } = require("firebase-admin/messaging");

initializeApp();
const db = getFirestore();

// ---------------------------------------------------------------- helpers ----
function tsToDate(ts) {
  if (!ts) return null;
  return typeof ts.toDate === "function" ? ts.toDate() : new Date(ts);
}
function atMorning(d) {
  const e = new Date(d);
  e.setHours(9, 0, 0, 0);
  return e;
}
function endOfDay(d) {
  const e = new Date(d);
  e.setHours(23, 59, 59, 999);
  return e;
}
function doseIntervalDays(freq) {
  const f = (freq || "").toLowerCase();
  if (f === "weekly") return 7;
  if (f === "monthly") return 30;
  return 1; // once daily / BID / TID
}
const DAY_MS = 24 * 60 * 60 * 1000;

// ------------------------------------------------- public Pet ID card (7.4) ----
exports.getPublicPetCard = onCall(async (req) => {
  const shareId = req.data && req.data.shareId;
  if (!shareId || typeof shareId !== "string") {
    throw new HttpsError("invalid-argument", "shareId is required");
  }
  const snap = await db
    .collection("pets")
    .where("shareId", "==", shareId)
    .limit(1)
    .get();
  if (snap.empty) {
    throw new HttpsError("not-found", "No pet card for this link");
  }
  const petDoc = snap.docs[0];
  const p = petDoc.data();

  // Latest rabies next-due date.
  let rabies = null;
  const vaccs = await db
    .collection("vaccinations")
    .where("petId", "==", petDoc.id)
    .get();
  vaccs.forEach((d) => {
    const v = d.data();
    if ((v.vaccineType || "").toLowerCase().includes("rabies") && v.nextDueDate) {
      const nd = tsToDate(v.nextDueDate);
      if (!rabies || nd > rabies) rabies = nd;
    }
  });

  const iso = (ts) => (tsToDate(ts) ? tsToDate(ts).toISOString() : null);
  return {
    name: p.name || "",
    species: p.species || "",
    breed: p.breed || "",
    dob: iso(p.dob),
    photoUrl: p.photoUrl || null,
    microchip: p.microchipNumber || null,
    rabiesTag: p.rabiesTagNumber || null,
    shareId: p.shareId || null,
    rabiesValidTill: rabies ? rabies.toISOString() : null,
  };
});

// ----------------------------------------------- daily reminder engine (7.1) ----
exports.dailyReminders = onSchedule("every day 08:00", async () => {
  const now = new Date();
  const soon = new Date(now.getTime() + 7 * DAY_MS);
  await remindDue("vaccinations", "Vaccination due", now, soon);
  await remindDue("dewormings", "Deworming due", now, soon);
  await handleMedications(now);
  await remindVisits(now, soon);
});

// Only clinic-verified records drive reminders (v1.1). Legacy docs have no
// `verified` field → treat as verified (they were clinic-entered).
function isVerified(d) {
  return d.verified !== false;
}

async function remindDue(coll, title, now, soon) {
  const snap = await db
    .collection(coll)
    .where("nextDueDate", ">=", Timestamp.fromDate(now))
    .where("nextDueDate", "<=", Timestamp.fromDate(soon))
    .get();
  for (const doc of snap.docs) {
    const d = doc.data();
    if (!isVerified(d)) continue;
    await notifyPetOwner(d.petId, title, "is coming up soon.");
  }
}

// Visit reminder (v1.1 §3.6): a vet-recommended next-visit date coming due.
async function remindVisits(now, soon) {
  const snap = await db
    .collection("visits")
    .where("nextVisitRecommended", ">=", Timestamp.fromDate(now))
    .where("nextVisitRecommended", "<=", Timestamp.fromDate(soon))
    .get();
  for (const doc of snap.docs) {
    const d = doc.data();
    await notifyPetOwner(d.petId, "Checkup due", "is due for a checkup.");
  }
}

async function handleMedications(now) {
  const snap = await db
    .collection("medications")
    .where("active", "==", true)
    .get();
  for (const doc of snap.docs) {
    const m = doc.data();
    if (!isVerified(m)) continue;
    const end = tsToDate(m.endDate);
    if (end && end < now) {
      await doc.ref.update({ active: false });
      continue;
    }
    const nextDose = tsToDate(m.nextDoseAt);
    if (nextDose && nextDose <= endOfDay(now)) {
      await notifyPetOwner(
        m.petId, "Medication due", `${m.drugName} is due.`, "record");
      const advanced = new Date(
        nextDose.getTime() + doseIntervalDays(m.frequency) * DAY_MS
      );
      await doc.ref.update({
        nextDoseAt: Timestamp.fromDate(advanced),
        active: !(end && advanced > end),
      });
    }
  }
}

// Reminders that mean "come in" deep-link to booking; a medication dose is
// something the owner does at home, so it opens the record instead. The app
// reads `target` on tap (spec v1.1 §3.6, reminder->booking conversion).
async function notifyPetOwner(petId, title, body, target = "book") {
  const petDoc = await db.collection("pets").doc(petId).get();
  if (!petDoc.exists) return;
  const pet = petDoc.data();
  const ownerDoc = await db.collection("owners").doc(pet.ownerId).get();
  const token = ownerDoc.exists ? ownerDoc.data().fcmToken : null;
  if (!token) return;
  try {
    await getMessaging().send({
      token,
      notification: { title, body: `${pet.name || "Your pet"}: ${body}` },
      data: { petId, target },
    });
  } catch (e) {
    console.error("FCM send failed for pet", petId, e.message);
  }
}

// -------------------------------- ensure medication schedule computed (6.7) ----
exports.onMedicationCreated = onDocumentCreated(
  "medications/{id}",
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const m = snap.data();
    if (m.nextDoseAt && typeof m.active === "boolean") return; // already set

    const start = tsToDate(m.startDate) || new Date();
    // Match the client: an N-day course ends on its Nth dose day; no duration
    // and no explicit end ⇒ open-ended (end = null, always active).
    let end = tsToDate(m.endDate);
    if (!end && m.durationDays) {
      end = new Date(atMorning(start).getTime() + (m.durationDays - 1) * DAY_MS);
    }
    const interval = doseIntervalDays(m.frequency || "Once daily");
    const now = new Date();
    let next = atMorning(start);
    while (next < now) next = new Date(next.getTime() + interval * DAY_MS);

    await snap.ref.update({
      endDate: end ? Timestamp.fromDate(end) : null,
      nextDoseAt: Timestamp.fromDate(next),
      active: !end || now <= endOfDay(end),
    });
  }
);
