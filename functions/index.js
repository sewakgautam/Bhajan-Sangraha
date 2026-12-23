const { onSchedule } = require('firebase-functions/v2/scheduler');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');

initializeApp();

const db = getFirestore();
const ROTATION_DOC = db.collection('meta').doc('quote_rotation');

// All installs of the app subscribe to this topic on launch — see
// lib/services/notification_service.dart:dailyQuoteTopic. Keep the two in sync.
const TOPIC = 'daily_gita_quote';

// Rotates through gita_quotes in `number` order, one per day, wrapping back
// to the start once every quote has been sent. Runs at 6am Nepal time.
exports.sendDailyGitaQuote = onSchedule(
  { schedule: '0 6 * * *', timeZone: 'Asia/Kathmandu' },
  async () => {
    const quotesSnap = await db
      .collection('gita_quotes')
      .where('is_active', '==', true)
      .orderBy('number')
      .get();

    if (quotesSnap.empty) {
      console.log('No active gita_quotes to send — skipping.');
      return;
    }

    const quotes = quotesSnap.docs.map((doc) => ({ id: doc.id, ...doc.data() }));

    const rotationSnap = await ROTATION_DOC.get();
    const lastIndex = rotationSnap.exists ? (rotationSnap.data().last_index ?? -1) : -1;
    const nextIndex = (lastIndex + 1) % quotes.length;
    const quote = quotes[nextIndex];

    const body = quote.meaning_devanagari
      ? `${quote.text_devanagari}\n\nअर्थ: ${quote.meaning_devanagari}`
      : quote.text_devanagari;

    // Deliberately a data-only message (no top-level `notification` field):
    // that stops Android from auto-rendering its own flattened, single-line
    // notification and hands rendering entirely to the app, which builds it
    // with BigTextStyle so the blank line before "अर्थ:" actually survives on
    // screen — see lib/services/notification_service.dart.
    await getMessaging().send({
      topic: TOPIC,
      data: {
        title: 'आजको श्रीमद्भगवद गीता वचन',
        body,
        quote_id: quote.id,
        chapter_verse: quote.chapter_verse || '',
      },
    });

    await ROTATION_DOC.set(
      { last_index: nextIndex, last_sent_at: FieldValue.serverTimestamp() },
      { merge: true },
    );

    console.log(`Sent quote #${quote.number} (rotation index ${nextIndex} of ${quotes.length}).`);
  },
);

// ------------------------------------------------- Identity transfer
//
// Firebase Auth cannot merge two uids. When someone using the anonymous
// identity the mandali feature creates signs in with a Google account that
// is already a Firebase user of its own, `linkWithCredential` fails with
// `credential-already-in-use` and the only way forward is to sign in as the
// existing account — abandoning the anonymous uid.
//
// The uid cannot be kept, but everything keyed to it CAN move, and must:
// a mandali member row carries the person's name, their position in the
// kirtan line and possibly their representative rights, and `admins` holds
// uids. Leaving that behind means their name sits in the group with nobody
// able to edit it, and a representative's group loses its representative.
// The app used to warn about exactly that and make the person choose. There
// is nothing to choose: the data should follow them.
//
// Why a function rather than the client: the security rules deliberately
// refuse a joiner who sets their own `position` (otherwise anyone could
// jump the kirtan queue) and refuse anyone deleting a row that is not
// theirs. Both are needed here, and relaxing them for this case would mean
// encoding the whole transfer in rules. The Admin SDK bypasses them, so the
// rules stay as strict as they were.
//
// Two legs, because each one can only be authenticated as a different uid:
//   1. prepareIdentityTransfer, called while still signed in as the
//      anonymous uid, mints a one-time token naming it.
//   2. claimIdentityTransfer, called once signed in as the real account,
//      presents the token and does the move.
//
// Nothing is destroyed before its replacement exists, and the token is kept
// on the device until leg 2 succeeds, so an app killed between the legs
// retries on next launch instead of stranding the membership.

const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { randomBytes } = require('crypto');

const TRANSFERS = db.collection('identity_transfers');
const TRANSFER_TTL_MS = 60 * 60 * 1000;
const MAX_MANDALIS = 50;

exports.prepareIdentityTransfer = onCall(async (request) => {
  const fromUid = request.auth?.uid;
  if (!fromUid) {
    throw new HttpsError('unauthenticated', 'Sign-in required.');
  }

  // The device supplies these: there is no way to ask Firestore "which
  // groups is this uid in" without a collection-group index, which is the
  // same reason the app keeps the list locally (see MyMandalis).
  const raw = Array.isArray(request.data?.mandaliIds) ? request.data.mandaliIds : [];
  const mandaliIds = [...new Set(raw.filter((id) => typeof id === 'string' && id.length > 0))]
    .slice(0, MAX_MANDALIS);

  const token = randomBytes(24).toString('hex');
  await TRANSFERS.doc(token).set({
    fromUid,
    mandaliIds,
    claimed: false,
    createdAt: FieldValue.serverTimestamp(),
    expiresAt: Date.now() + TRANSFER_TTL_MS,
  });

  return { token };
});

exports.claimIdentityTransfer = onCall(async (request) => {
  const toUid = request.auth?.uid;
  if (!toUid) {
    throw new HttpsError('unauthenticated', 'Sign-in required.');
  }
  const token = request.data?.token;
  if (typeof token !== 'string' || token.length === 0) {
    throw new HttpsError('invalid-argument', 'A transfer token is required.');
  }

  const ref = TRANSFERS.doc(token);
  const snap = await ref.get();
  if (!snap.exists) {
    throw new HttpsError('not-found', 'That transfer is no longer available.');
  }
  const transfer = snap.data();

  // Already done. Reported as success, not an error: the device retries
  // until it hears a yes, and a retry after a reply that was lost on the
  // way back must not look like a failure.
  if (transfer.claimed === true) {
    return { moved: [], alreadyClaimed: true, mandaliIds: transfer.mandaliIds ?? [] };
  }
  if (typeof transfer.expiresAt === 'number' && Date.now() > transfer.expiresAt) {
    await ref.delete();
    throw new HttpsError('deadline-exceeded', 'That transfer has expired.');
  }

  const fromUid = transfer.fromUid;
  // The link succeeded after all, or the same account claimed it. Nothing
  // to move, and moving a uid onto itself would delete the only row.
  if (!fromUid || fromUid === toUid) {
    await ref.update({ claimed: true, claimedAt: FieldValue.serverTimestamp(), toUid });
    return { moved: [], mandaliIds: transfer.mandaliIds ?? [] };
  }

  const mandaliIds = Array.isArray(transfer.mandaliIds) ? transfer.mandaliIds : [];
  const moved = [];

  for (const id of mandaliIds) {
    try {
      const didMove = await db.runTransaction(async (tx) => {
        const mandaliRef = db.collection('mandalis').doc(id);
        const membersRef = mandaliRef.collection('members');
        const fromRef = membersRef.doc(fromUid);
        const toRef = membersRef.doc(toUid);

        const [mandaliSnap, fromSnap, toSnap] = await Promise.all([
          tx.get(mandaliRef),
          tx.get(fromRef),
          tx.get(toRef),
        ]);

        if (!mandaliSnap.exists) return false;
        const mandali = mandaliSnap.data();
        const wasAdmin = Array.isArray(mandali.admins) && mandali.admins.includes(fromUid);

        if (!fromSnap.exists && !wasAdmin && mandali.createdBy !== fromUid) {
          return false;
        }

        if (fromSnap.exists) {
          if (toSnap.exists) {
            // Both rows exist, so the person would be in the group twice.
            // Keep the one they can now edit and correct the counter, which
            // was incremented once per row.
            tx.delete(fromRef);
            // `admins` moves across below, and the row has to agree with it:
            // otherwise this account holds a representative's powers while
            // its own row still says plain member.
            const keep = {};
            if (wasAdmin && toSnap.data().role !== 'admin') keep.role = 'admin';
            // Likewise the turn in the line, which only the old row had.
            if (toSnap.data().position == null && fromSnap.data().position != null) {
              keep.position = fromSnap.data().position;
            }
            if (Object.keys(keep).length > 0) tx.update(toRef, keep);
            if (typeof mandali.memberCount === 'number') {
              tx.update(mandaliRef, { memberCount: Math.max(0, mandali.memberCount - 1) });
            }
          } else {
            // Verbatim, position and role included: this is the same person
            // in the same place in the line, holding a different uid.
            tx.set(toRef, {
              ...fromSnap.data(),
              transferredAt: FieldValue.serverTimestamp(),
            });
            tx.delete(fromRef);
          }
        }

        const patch = {};
        if (wasAdmin) {
          const admins = mandali.admins.filter((uid) => uid !== fromUid);
          if (!admins.includes(toUid)) admins.push(toUid);
          // The rules hold a mandali to at least one admin, and so does this.
          patch.admins = admins.length > 0 ? admins : [toUid];
        }
        if (mandali.createdBy === fromUid) patch.createdBy = toUid;
        if (Object.keys(patch).length > 0) {
          patch.updatedAt = FieldValue.serverTimestamp();
          tx.update(mandaliRef, patch);
        }

        return true;
      });

      if (didMove) moved.push(id);

      // Who is coming to each kirtan is keyed by uid too. Outside the
      // transaction: there is no bound on how many sessions a long-running
      // mandali has, and an rsvp left behind is a stale "yes" nobody can
      // withdraw, not a broken group — worth doing, not worth failing over.
      const sessions = await db
        .collection('mandalis').doc(id)
        .collection('sessions').get();
      for (const session of sessions.docs) {
        const rsvps = session.ref.collection('rsvps');
        const fromRsvp = await rsvps.doc(fromUid).get();
        if (!fromRsvp.exists) continue;
        await rsvps.doc(toUid).set(fromRsvp.data(), { merge: true });
        await rsvps.doc(fromUid).delete();
      }
    } catch (err) {
      // One unreachable group must not strand the others. The token stays
      // unclaimed so the device retries the whole set.
      console.error(`identity transfer ${fromUid} -> ${toUid} failed for mandali ${id}`, err);
      throw new HttpsError('internal', 'Some groups could not be moved. Try again.');
    }
  }

  await ref.update({
    claimed: true,
    claimedAt: FieldValue.serverTimestamp(),
    toUid,
    moved,
  });

  console.log(`identity transfer ${fromUid} -> ${toUid} moved ${moved.length}/${mandaliIds.length}`);
  return { moved, mandaliIds };
});
