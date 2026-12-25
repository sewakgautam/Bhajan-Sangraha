// Asking to join a mandali: the rules, with the rollout switch both ways, and
// the functions. LOCAL emulators only:
//   firebase emulators:exec --only auth,firestore --project demo-bhajan "node tool/mandali_requests_test.js"
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const HOST = process.env.FIRESTORE_EMULATOR_HOST;
if (!HOST) throw new Error('emulators only');
const PROJECT = process.env.GCLOUD_PROJECT;
const fns = require('../functions/index.js');
const { getFirestore, Timestamp } = require('../functions/node_modules/firebase-admin/lib/firestore');
const { getMessaging } = require('../functions/node_modules/firebase-admin/lib/messaging');
const db = getFirestore();
const RULES = fs.readFileSync(path.join(__dirname, '../firestore.rules'), 'utf8');

const docs = `projects/${PROJECT}/databases/(default)/documents`;
const b64 = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
const token = (uid) => `${b64({ alg: 'none' })}.${b64({ sub: uid, user_id: uid, aud: PROJECT, iss: `https://securetoken.google.com/${PROJECT}`, iat: 1, exp: 9999999999 })}.`;
const enc = (v) => Array.isArray(v) ? { arrayValue: { values: v.map(enc) } } : typeof v === 'number' ? { integerValue: String(v) } : { stringValue: v };
const fields = (o) => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, enc(v)]));
const call = async (uid, method, p, body) => {
  const r = await fetch(`http://${HOST}/v1/${docs}${p}`, {
    method, headers: { ...(uid && { Authorization: `Bearer ${token(uid)}` }), 'Content-Type': 'application/json' }, body: body && JSON.stringify(body) });
  const text = await r.text();
  if (![200, 403, 404].includes(r.status)) throw new Error(`${method} ${p}: ${r.status} ${text}`);
  return r.status !== 403;
};
const read = (uid, p) => call(uid, 'GET', `/${p}`);
const commit = (uid, ...writes) => call(uid, 'POST', ':commit', { writes });
const set = (p, o, stamps = []) => ({ update: { name: `${docs}/${p}`, fields: fields(o) },
  updateTransforms: stamps.map((f) => ({ fieldPath: f, setToServerValue: 'REQUEST_TIME' })) });
const del = (p) => ({ delete: `${docs}/${p}` });
const count = (n) => ({ update: { name: `${docs}/mandalis/G`, fields: {} }, updateMask: { fieldPaths: [] },
  updateTransforms: [{ fieldPath: 'memberCount', increment: enc(n) }] });

let n = 0;
const check = async (what, got, want) => { n++; assert.equal(await got, want, what); };

async function rules(oldApps) {
  const source = RULES.replace(/(function oldAppsMayStillJoin\(\) \{\s*return )\w+;/, `$1${oldApps};`);
  assert(source.includes(`return ${oldApps};`));
  const r = await fetch(`http://${HOST}/emulator/v1/projects/${PROJECT}:securityRules`, { method: 'PUT',
    body: JSON.stringify({ rules: { files: [{ name: 'firestore.rules', content: source }] } }) });
  assert(r.ok, await r.text());
  await db.recursiveDelete(db.collection('mandalis'));
  const g = db.doc('mandalis/G');
  await g.set({ name: 'G', createdBy: 'rep', admins: ['rep'], mode: 'line', memberCount: 2 });
  await g.collection('members').doc('rep').set({ name: 'Rep', role: 'admin', position: 1 });
  await g.collection('members').doc('sita').set({ name: 'Sita', role: 'member', position: 2 });
  await g.collection('sessions').doc('s').set({ venueLabel: 'x', status: 'upcoming' });
  await g.collection('sessions/s/rsvps').doc('sita').set({ name: 'Sita', status: 'yes' });

  const ask = (uid, p = uid, o = { name: 'Maya' }) => commit(uid, set(`mandalis/G/requests/${p}`, o, ['createdAt']));
  const row = (uid, o) => set(`mandalis/G/members/${uid}`, o);
  const T = `[old apps ${oldApps}] `;

  // Asking.
  await check(T + 'a stranger asks', ask('maya'), true);
  await check(T + 'and corrects the name', ask('maya', 'maya', { name: 'Maya Devi' }), true);
  await check(T + 'signed out', ask(null, 'x'), false);
  await check(T + 'for somebody else', ask('eve', 'bob'), false);
  await check(T + 'with no name', ask('eve', 'eve', { name: '' }), false);
  await check(T + 'with a very long name', ask('eve', 'eve', { name: 'a'.repeat(61) }), false);
  await check(T + 'with something extra', ask('eve', 'eve', { name: 'E', role: 'admin' }), false);
  await check(T + 'with a made-up time', commit('eve', set('mandalis/G/requests/eve', { name: 'E', createdAt: 'x' })), false);
  await check(T + 'when already a member', ask('sita'), false);
  await check(T + 'a mandali that does not exist', commit('eve', set('mandalis/NONE/requests/eve', { name: 'E' }, ['createdAt'])), false);

  // Seeing.
  await check(T + 'their own request', read('maya', 'mandalis/G/requests/maya'), true);
  await check(T + 'their own row, which is not there', read('maya', 'mandalis/G/members/maya'), true);
  await check(T + 'the name behind the code', read('maya', 'mandalis/G'), true);
  await check(T + "somebody else's request", read('eve', 'mandalis/G/requests/maya'), false);
  await check(T + 'the requests, as a member', read('sita', 'mandalis/G/requests'), false);
  await check(T + 'the requests, as a representative', read('rep', 'mandalis/G/requests'), true);
  for (const p of ['members', 'members/sita', 'sessions', 'sessions/s', 'sessions/s/rsvps']) {
    await check(`${T}${p}, waiting`, read('maya', `mandalis/G/${p}`), oldApps);
    await check(`${T}${p}, as a member`, read('sita', `mandalis/G/${p}`), true);
    await check(`${T}${p}, signed out`, read(null, `mandalis/G/${p}`), false);
  }
  await check(T + 'answering for a kirtan without being in it',
    commit('eve', set('mandalis/G/sessions/s/rsvps/eve', { name: 'E', status: 'yes' })), oldApps);

  // Getting in.
  await check(T + 'approving oneself with a number', commit('maya', row('maya', { name: 'M', role: 'member', position: 1 })), false);
  await check(T + 'making oneself representative', commit('maya', row('maya', { name: 'M', role: 'admin' })), false);
  await check(T + 'a member lets somebody in', commit('sita', row('maya', { name: 'M', role: 'member' })), false);
  await check(T + 'the representative adds who never asked', commit('rep', row('bob', { name: 'B', role: 'member' })), false);
  await check(T + 'or adds them as a representative', commit('rep', row('maya', { name: 'M', role: 'admin' })), false);
  await check(T + 'the representative approves', commit('rep', row('maya', { name: 'Maya Devi', role: 'member', position: 3 }), count(1), del('mandalis/G/requests/maya')), true);
  await check(T + 'now reads the members', read('maya', 'mandalis/G/members'), true);
  await check(T + 'and answers for a kirtan', commit('maya', set('mandalis/G/sessions/s/rsvps/maya', { name: 'M', status: 'yes' })), true);
  await check(T + 'corrects their own name', commit('maya', { ...row('maya', { name: 'MD' }), updateMask: { fieldPaths: ['name'] } }), true);
  await check(T + 'but not their number', commit('maya', { ...row('maya', { position: 1 }), updateMask: { fieldPaths: ['position'] } }), false);
  await check(T + 'joining the old way', commit('old', row('old', { name: 'O', role: 'member' })), oldApps);
  await check(T + 'counting oneself in', commit('old', count(1)), oldApps);

  // Taking back, turning down, leaving.
  await ask('eve'); await ask('bob');
  await check(T + "removing somebody else's request", commit('eve', del('mandalis/G/requests/bob')), false);
  await check(T + 'taking it back', commit('eve', del('mandalis/G/requests/eve')), true);
  await check(T + 'turning it down', commit('rep', del('mandalis/G/requests/bob')), true);
  await check(T + 'leaving', commit('maya', del('mandalis/G/members/maya')), true);
  await check(T + 'counting oneself out', commit('maya', count(-1)), true);
  await check(T + 'a new mandali', commit('new', set('mandalis/NEW', { name: 'N', createdBy: 'new', mode: 'line', admins: ['new'] })), true);
  await check(T + 'with its maker first in it', commit('new', set('mandalis/NEW/members/new', { name: 'N', role: 'admin', position: 1 })), true);
}

async function functions() {
  await db.recursiveDelete(db.collection('mandalis'));
  const has = async (p) => (await db.doc(p).get()).exists;
  const sent = [];
  getMessaging().sendEach = async (m) => { sent.push(...m); return { responses: m.map(() => ({})) }; };
  const event = (id, uid, data) => ({ params: { id, uid }, data: { data: () => data } });
  const g = db.doc('mandalis/GGGG');
  await g.set({ name: 'G', createdBy: 'rep', admins: ['rep', 'rep2', 'rep3'], memberCount: 1 });
  await g.collection('requests').doc('maya').set({ name: 'Maya' });
  const at = (ms) => Timestamp.fromMillis(ms);
  await db.doc('user_activity/rep').set({ fcm_token: 'T1', fcm_token_updated_at: at(1), app_locale: 'en' });
  await db.doc('user_activity/rep2').set({ fcm_token: 'T2', fcm_token_updated_at: at(1) });
  await db.doc('user_activity/other').set({ fcm_token: 'T2', fcm_token_updated_at: at(9) }); // rep2's phone, now another's
  await db.doc('user_activity/maya').set({ fcm_token: 'T3', fcm_token_updated_at: at(1) });

  await fns.mandaliRequestMade.run(event('GGGG', 'maya', { name: 'Maya' }));
  assert.deepEqual(sent.map((m) => [m.token, m.data]), [['T1',
    { type: 'mandali_request', mandali_id: 'GGGG', mandali: 'G', name: 'Maya', count: '1', lang: 'en' }]]);
  await fns.mandaliRequestMade.run(event('GGGG', 'maya', { name: 'Maya' }));
  assert.equal(sent.length, 1, 'not again within the minute');
  await fns.mandaliRequestAnswered.run(event('GGGG', 'maya'));
  assert.equal(sent.length, 1, 'nothing on a no');
  await g.collection('members').doc('maya').set({ name: 'Maya', role: 'member' });
  await fns.mandaliRequestAnswered.run(event('GGGG', 'maya'));
  assert.deepEqual([sent[1].token, sent[1].data], ['T3', { type: 'mandali_added', mandali_id: 'GGGG', mandali: 'G', lang: 'ne' }]);
  await fns.mandaliRequestMade.run(event('NONE', 'maya', { name: 'Maya' }));

  // A request follows the person onto their account.
  await g.collection('requests').doc('anon').set({ name: 'Anon' });
  const { token: t } = await fns.prepareIdentityTransfer.run({ auth: { uid: 'anon', token: {} }, data: { mandaliIds: ['GGGG'] } });
  await fns.claimIdentityTransfer.run({ auth: { uid: 'real', token: {} }, data: { token: t } });
  assert.equal((await db.doc('mandalis/GGGG/requests/real').get()).data().name, 'Anon');
  assert(!(await has('mandalis/GGGG/requests/anon')));

  // And goes with the account.
  await fns.deleteAccount.run({ auth: { uid: 'real', token: {} }, data: { mandaliIds: ['GGGG'] } });
  assert(!(await has('mandalis/GGGG/requests/real')));
  assert(await has('mandalis/GGGG/members/maya'));
}

(async () => {
  await rules(true);
  await rules(false);
  await functions();
  console.log(`requests to join: ${n} rule checks and the functions passed`);
  process.exit(0);
})().catch((e) => { console.error(e); process.exit(1); });
