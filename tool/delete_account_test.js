// Runs the deleteAccount function against LOCAL emulators only:
//   firebase emulators:exec --only auth,firestore --project demo-bhajan "node tool/delete_account_test.js"
const assert = require('assert');
if (!process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_AUTH_EMULATOR_HOST) throw new Error('emulators only');
const { deleteAccount } = require('../functions/index.js');
const { getFirestore, Timestamp } = require('../functions/node_modules/firebase-admin/lib/firestore');
const { getAuth } = require('../functions/node_modules/firebase-admin/lib/auth');
const db = getFirestore();
const run = (uid, mandaliIds) => deleteAccount.run({ auth: uid ? { uid, token: {} } : undefined, data: { mandaliIds } });
const has = async (path) => (await db.doc(path).get()).exists;
const day = 86400000;
const at = (days) => Timestamp.fromMillis(Date.now() + days * day);

(async () => {
  await getAuth().createUser({ uid: 'me', email: 'me@example.com' });
  await getAuth().createUser({ uid: 'other', email: 'other@example.com' });
  await getAuth().createUser({ uid: 'oldanon' });
  const put = (p, d) => db.doc(p).set(d);
  await put('users/me', { mandalis: ['LINE'], font_size: 20 });
  await put('users/me/bookmarks/mantra:gayatri', { bhajan_id: 'x' });
  await put('users/other', { font_size: 18 });
  for (const u of ['me', 'other', 'oldanon']) {
    await put(`user_activity/${u}`, { uid: u, fcm_token: 't' });
    await put(`user_activity_daily/${u}_2026-12-23`, { uid: u });
    await put(`feedback/${u}`, { uid: u, message: 'm' });
  }
  await put('feedback/nobody', { message: 'm' });
  await put('identity_transfers/t', { fromUid: 'oldanon', toUid: 'me', claimed: true });
  // Only representative, with others: the next in line takes over.
  await put('mandalis/LINE', { name: 'L', createdBy: 'me', admins: ['me'], memberCount: 3 });
  await put('mandalis/LINE/members/me', { name: 'Me', role: 'admin', position: 1 });
  await put('mandalis/LINE/members/late', { name: 'Late', role: 'member', position: 3 });
  await put('mandalis/LINE/members/other', { name: 'Other', role: 'member', position: 2 });
  await put('mandalis/LINE/sessions/next', { hostUid: 'me', createdBy: 'me', venueLabel: 'Me ko', scheduledAt: at(3) });
  await put('mandalis/LINE/sessions/past', { hostUid: 'me', createdBy: 'me', venueLabel: 'Me ko', scheduledAt: at(-3) });
  await put('mandalis/LINE/sessions/theirs', { hostUid: 'other', createdBy: 'me', venueLabel: 'Other ko', scheduledAt: at(9) });
  for (const u of ['me', 'other']) await put(`mandalis/LINE/sessions/next/rsvps/${u}`, { name: u, status: 'yes' });
  // Alone in it, and not on any list: found through admins, and goes.
  await put('mandalis/SOLO', { name: 'S', createdBy: 'me', admins: ['me'], memberCount: 1 });
  await put('mandalis/SOLO/members/me', { name: 'Me', role: 'admin' });
  await put('mandalis/SOLO/sessions/a', { venueLabel: 'x' });
  await put('mandalis/SOLO/sessions/a/rsvps/me', { name: 'Me' });
  // An ordinary member, known to the phone only.
  await put('mandalis/MEMB', { name: 'M', createdBy: 'other', admins: ['other'], memberCount: 2 });
  await put('mandalis/MEMB/members/me', { name: 'Me', role: 'member' });
  await put('mandalis/MEMB/members/other', { name: 'Other', role: 'admin' });
  // Somebody else's, named by a dishonest phone.
  await put('mandalis/ELSE', { name: 'E', createdBy: 'other', admins: ['other'], memberCount: 1 });
  await put('mandalis/ELSE/members/other', { name: 'Other', role: 'admin' });

  await assert.rejects(run(null, []), { code: 'unauthenticated' });
  for (let i = 0; i < 2; i++) { // the second is a repeat after a lost answer
    assert.deepStrictEqual(await run('me', ['MEMB', 'ELSE', 'a/b', 7, 'NONE']), { deleted: true });
    for (const p of ['users/me', 'users/me/bookmarks/mantra:gayatri', 'user_activity/me', 'user_activity/oldanon',
      'user_activity_daily/me_2026-12-23', 'user_activity_daily/oldanon_2026-12-23', 'feedback/me', 'identity_transfers/t',
      'mandalis/LINE/members/me', 'mandalis/LINE/sessions/next/rsvps/me', 'mandalis/MEMB/members/me',
      'mandalis/SOLO', 'mandalis/SOLO/members/me', 'mandalis/SOLO/sessions/a', 'mandalis/SOLO/sessions/a/rsvps/me',
    ]) assert(!(await has(p)), `${p} still there`);
    for (const p of ['users/other', 'user_activity/other', 'user_activity_daily/other_2026-12-23', 'feedback/other',
      'feedback/nobody', 'mandalis/LINE/sessions/next/rsvps/other', 'mandalis/ELSE/members/other', 'mandalis/MEMB/members/other',
    ]) assert(await has(p), `${p} is gone`);
    const line = (await db.doc('mandalis/LINE').get()).data();
    assert.deepStrictEqual([line.admins, line.createdBy, line.memberCount], [['other'], 'other', 2]);
    assert.equal((await db.doc('mandalis/LINE/members/other').get()).data().role, 'admin');
    assert.equal((await db.doc('mandalis/MEMB').get()).data().memberCount, 1);
    assert.equal((await db.doc('mandalis/ELSE').get()).data().memberCount, 1);
    const s = Object.fromEntries((await db.collection('mandalis/LINE/sessions').get()).docs.map((d) => [d.id, d.data()]));
    assert(!JSON.stringify(s).includes('"me"') && !JSON.stringify(s).includes('Me ko'));
    assert.equal(s.theirs.venueLabel, 'Other ko');
    assert.notEqual(s.next.venueLabel, s.past.venueLabel);
  }
  await assert.rejects(getAuth().getUser('me')); await assert.rejects(getAuth().getUser('oldanon'));
  await getAuth().getUser('other');
  console.log('deleteAccount: all checks passed');
  process.exit(0);
})().catch((e) => { console.error(e); process.exit(1); });
