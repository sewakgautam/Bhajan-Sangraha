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

        const [mandaliSnap, fromSnap, toSnap, askedSnap] = await Promise.all([
          tx.get(mandaliRef),
          tx.get(fromRef),
          tx.get(toRef),
          tx.get(mandaliRef.collection('requests').doc(fromUid)),
        ]);

        if (!mandaliSnap.exists) return false;
        const mandali = mandaliSnap.data();

        // Still waiting to be let in: the question moves with the person.
        if (askedSnap.exists) {
          if (!toSnap.exists && !fromSnap.exists) {
            tx.set(mandaliRef.collection('requests').doc(toUid), askedSnap.data());
          }
          tx.delete(askedSnap.ref);
        }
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

// ----------------------------------------------------- Asking to join
//
// Two pushes: "Maya is asking to join" to the representatives, and "you were
// added" to the person who asked. Only a convenience. The app finds both out
// by itself when it is opened and every six hours, so nothing here is retried.
//
// Data-only, like the daily verse, and written out by the app in its own
// language: see MandaliReminderService.showPush.

const { onDocumentCreated, onDocumentDeleted } = require('firebase-functions/v2/firestore');

// Beside the database. One instance: it is plenty, it caps what a flood of
// requests can cost, and it makes the memory below the whole picture.
const NOTICE = {
  document: 'mandalis/{id}/requests/{uid}',
  region: 'asia-south1',
  maxInstances: 1,
  retry: false,
};
const REQUEST_NOTICE_EVERY_MS = 60 * 1000;
const lastRequestNotice = new Map();

/** Sends `data` to the phones these people last used. */
async function pushTo(uids, data) {
  if (uids.length === 0) return;
  const rows = await db.getAll(
    ...uids.slice(0, 20).map((uid) => db.collection('user_activity').doc(uid)),
  );
  const messages = [];
  for (const row of rows) {
    const token = row.data()?.fcm_token;
    if (typeof token !== 'string' || token === '') continue;
    // A phone two accounts have used is on both rows. It belongs to whoever
    // had it last, and must not show the other one's mandali.
    const holders = (await db.collection('user_activity').where('fcm_token', '==', token).get()).docs;
    const since = (d) => d.data().fcm_token_updated_at?.toMillis?.() ?? 0;
    const holder = holders.reduce((a, b) => (since(b) > since(a) ? b : a), row);
    if (holder.id !== row.id) continue;
    messages.push({
      token,
      data: { ...data, lang: row.data().app_locale === 'en' ? 'en' : 'ne' },
      android: { priority: 'high', ttl: 24 * 60 * 60 * 1000 },
    });
  }
  if (messages.length === 0) return;
  const { responses } = await getMessaging().sendEach(messages);
  for (const r of responses) if (r.error) console.log(`mandali notice not sent: ${r.error.code}`);
}

exports.mandaliRequestMade = onDocumentCreated(NOTICE, async (event) => {
  const { id } = event.params;
  // Somebody asking and taking it back all day must not ring all day.
  const now = Date.now();
  if (now - (lastRequestNotice.get(id) ?? 0) < REQUEST_NOTICE_EVERY_MS) return;
  if (lastRequestNotice.size > 5000) lastRequestNotice.clear();
  lastRequestNotice.set(id, now);

  const ref = db.collection('mandalis').doc(id);
  const [mandali, waiting] = await Promise.all([
    ref.get(),
    ref.collection('requests').count().get(),
  ]);
  if (!mandali.exists) return;
  await pushTo(mandali.data().admins ?? [], {
    type: 'mandali_request',
    mandali_id: id,
    mandali: String(mandali.data().name ?? ''),
    name: String(event.data?.data()?.name ?? ''),
    count: String(Math.max(1, waiting.data().count)),
  });
});

// A request goes away when it is answered or taken back. Only a yes leaves a
// member behind. A no is not pushed: the app says it, quietly, on the list.
exports.mandaliRequestAnswered = onDocumentDeleted(NOTICE, async (event) => {
  const { id, uid } = event.params;
  const ref = db.collection('mandalis').doc(id);
  const [mandali, member] = await Promise.all([
    ref.get(),
    ref.collection('members').doc(uid).get(),
  ]);
  if (!mandali.exists || !member.exists) return;
  await pushTo([uid], {
    type: 'mandali_added',
    mandali_id: id,
    mandali: String(mandali.data().name ?? ''),
  });
});

// ------------------------------------------------------ Account deletion
//
// Settings > Delete account, which Google Play requires of any app people can
// sign in to. A function because the rules, rightly, do not let a phone read
// or delete most of this: its own usage rows, or a mandali's `admins`.
//
// Everything is safe to repeat and the login goes last, so an attempt that
// fails part way, or whose answer is lost, is finished by the next one.

const { getAuth } = require('firebase-admin/auth');

const HOST_LEFT = 'घर तय हुन बाँकी'; // "house still to be decided"
const HOST_WAS = 'पुरानो सदस्यको घरमा'; // "at a former member's house"

/** Takes one person out of one mandali: their row, their rights, their name. */
async function leaveMandali(id, uid) {
  const ref = db.collection('mandalis').doc(id);
  await ref.collection('requests').doc(uid).delete();
  const abandoned = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) return false;
    const mandali = snap.data();
    const members = (await tx.get(ref.collection('members'))).docs;
    const others = members.filter((m) => m.id !== uid);
    const row = members.find((m) => m.id === uid);
    const admins = Array.isArray(mandali.admins) ? mandali.admins : [];
    const wasAdmin = admins.includes(uid);
    if (!row && !wasAdmin && mandali.createdBy !== uid) return false;

    const left = admins.filter((a) => a !== uid);
    if (wasAdmin && left.length === 0) {
      if (others.length === 0) return true;
      // Nobody else can run it. The next in the line takes over, rather than
      // the group being lost to everybody who is still in it.
      const place = (m) => m.data().position ?? Number.MAX_SAFE_INTEGER;
      const joined = (m) => m.data().joinedAt?.toMillis?.() ?? Number.MAX_SAFE_INTEGER;
      const next = others.sort((a, b) => place(a) - place(b) || joined(a) - joined(b))[0];
      left.push(next.id);
      tx.update(next.ref, { role: 'admin' });
    }

    const patch = { updatedAt: FieldValue.serverTimestamp() };
    if (wasAdmin) patch.admins = left;
    if (mandali.createdBy === uid) patch.createdBy = left[0] ?? null;
    if (row) {
      patch.memberCount = others.length;
      tx.delete(row.ref);
    }
    tx.update(ref, patch);
    return false;
  });

  if (abandoned) {
    await db.recursiveDelete(ref);
    return;
  }

  // Their answers, and their name where a kirtan is or was at their house.
  const sessions = (await ref.collection('sessions').get()).docs;
  const writer = db.bulkWriter();
  const writes = [];
  for (const session of sessions) {
    const data = session.data();
    writes.push(writer.delete(session.ref.collection('rsvps').doc(uid)));
    const patch = {};
    if (data.hostUid === uid) {
      patch.hostUid = null;
      const at = data.scheduledAt?.toMillis?.() ?? 0;
      patch.venueLabel = at > Date.now() ? HOST_LEFT : HOST_WAS;
    }
    if (data.createdBy === uid) patch.createdBy = null;
    if (Object.keys(patch).length > 0) writes.push(writer.update(session.ref, patch));
  }
  await Promise.all([writer.close(), ...writes]);
}

async function deleteWhere(collection, field, uid) {
  for (;;) {
    const snap = await db.collection(collection).where(field, '==', uid).limit(400).get();
    if (snap.empty) return;
    const batch = db.batch();
    snap.docs.forEach((d) => batch.delete(d.ref));
    await batch.commit();
  }
}

async function deleteLogin(uid) {
  try {
    await getAuth().deleteUser(uid);
  } catch (err) {
    if (err.code !== 'auth/user-not-found') throw err;
  }
}

exports.deleteAccount = onCall({ timeoutSeconds: 300 }, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Sign-in required.');

  try {
    // Which mandalis: what the phone knows, what the account carries, and any
    // it runs. A code that is not theirs costs nothing: only their own row,
    // rights and answers are ever touched.
    const account = await db.collection('users').doc(uid).get();
    const runs = await db.collection('mandalis').where('admins', 'array-contains', uid).get();
    const fromPhone = Array.isArray(request.data?.mandaliIds) ? request.data.mandaliIds : [];
    const carried = Array.isArray(account.data()?.mandalis) ? account.data().mandalis : [];
    const ids = [...new Set([...fromPhone.slice(0, 200), ...carried])]
      .filter((id) => typeof id === 'string' && /^[A-Z0-9]{4,8}$/.test(id));
    for (const id of new Set([...ids, ...runs.docs.map((d) => d.id)])) {
      await leaveMandali(id, uid);
    }

    // The anonymous identities this account took over when it first signed in
    // on a phone that was already in use, which have usage rows of their own.
    const taken = await db.collection('identity_transfers').where('toUid', '==', uid).get();
    const before = [];
    for (const doc of taken.docs) {
      const from = doc.data().fromUid;
      if (typeof from !== 'string' || from === uid) continue;
      const user = await getAuth().getUser(from).catch(() => null);
      if (!user || user.providerData.length === 0) before.push(from);
    }

    for (const id of [...before, uid]) {
      await db.recursiveDelete(db.collection('users').doc(id));
      await db.collection('user_activity').doc(id).delete();
      await deleteWhere('user_activity_daily', 'uid', id);
      await deleteWhere('feedback', 'uid', id);
      await deleteWhere('identity_transfers', 'fromUid', id);
    }
    // The logins last. `toUid` is how a repeat finds the old ones.
    for (const id of before) await deleteLogin(id);
    await deleteWhere('identity_transfers', 'toUid', uid);
    await deleteLogin(uid);
  } catch (err) {
    console.error('account deletion failed', err);
    throw new HttpsError('internal', 'Not finished. Try again.');
  }
  return { deleted: true };
});
