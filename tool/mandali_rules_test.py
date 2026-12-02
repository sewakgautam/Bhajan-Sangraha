"""End-to-end check that the mandali rules actually hold in production.

Two anonymous identities, A (creates the group) and B (joins it). Every
attack B should not be able to perform is attempted for real against the
deployed rules. Everything created is deleted at the end.
"""
import json, os, urllib.request, urllib.error, random, sys

# Read from the environment rather than hardcoding it.
#
# A Firebase Android/Web API key is public by design — this same value is in
# android/app/google-services.json and lib/firebase_options.dart, and ships
# inside the APK — so this is not protecting a secret. It is here because a
# third literal copy trips secret scanners, and an alert that is always a
# false positive is an alert nobody reads.
#
#   FIREBASE_WEB_API_KEY=... python3 tool/mandali_rules_test.py
KEY = os.environ.get('FIREBASE_WEB_API_KEY', '')
PROJ = os.environ.get('FIREBASE_PROJECT_ID', 'bhajan-sangraha-pahadilabs')

if not KEY:
    sys.exit(
        'Set FIREBASE_WEB_API_KEY first. The value is the apiKey in\n'
        'android/app/google-services.json or lib/firebase_options.dart.'
    )
BASE = f'https://firestore.googleapis.com/v1/projects/{PROJ}/databases/(default)/documents'

def anon():
    r = urllib.request.urlopen(urllib.request.Request(
        f'https://identitytoolkit.googleapis.com/v1/accounts:signUp?key={KEY}',
        data=b'{"returnSecureToken":true}',
        headers={'Content-Type': 'application/json'}, method='POST'))
    d = json.load(r)
    return d['idToken'], d['localId']

def call(tok, path, method='GET', body=None, query=''):
    req = urllib.request.Request(
        f'{BASE}/{path}{query}',
        data=json.dumps(body).encode() if body is not None else None,
        headers={'Authorization': f'Bearer {tok}', 'Content-Type': 'application/json'},
        method=method)
    try:
        return json.load(urllib.request.urlopen(req)), None
    except urllib.error.HTTPError as e:
        return None, e.code

S = lambda v: {'stringValue': v}
I = lambda v: {'integerValue': str(v)}
A = lambda vs: {'arrayValue': {'values': [S(v) for v in vs]}}

results = []
def check(label, got_ok, want_ok):
    ok = got_ok == want_ok
    results.append(ok)
    verdict = 'PASS' if ok else '*** FAIL ***'
    print(f"  [{verdict}] {label}  (expected {'allow' if want_ok else 'DENY'})")

ta, ua = anon()
tb, ub = anon()
print(f"A={ua[:10]}…  B={ub[:10]}…\n")

code = ''.join(random.choice('ABCDEFGHJKMNPQRSTUVWXYZ23456789') for _ in range(8))

# --- creation ---------------------------------------------------------
_, err = call(ta, f'mandalis?documentId={code}', 'POST', {'fields': {
    'name': S('Rules Test'), 'createdBy': S(ua), 'admins': A([ua]),
    'mode': S('line'), 'memberCount': I(1)}})
check('A creates a mandali naming itself admin', err is None, True)

bad = code + 'X'
_, err = call(tb, f'mandalis?documentId={bad[:8]}Z', 'POST', {'fields': {
    'name': S('Hijack'), 'createdBy': S(ub), 'admins': A([ua]),
    'mode': S('line')}})
check('B creates a mandali naming SOMEONE ELSE admin', err is None, False)

_, err = call(ta, f'mandalis/{code}/members/{ua}', 'PATCH', {'fields': {
    'name': S('Admin'), 'role': S('admin'), 'position': I(1)}})
check("A writes its own admin member row", err is None, True)

# --- joining ----------------------------------------------------------
doc, err = call(tb, f'mandalis/{code}')
check('B reads the mandali with the code', err is None, True)

_, err = call(tb, f'mandalis/{code}/members/{ub}', 'PATCH', {'fields': {
    'name': S('Joiner'), 'role': S('member')}})
check('B joins as a plain member', err is None, True)

# --- escalation attempts ---------------------------------------------
_, err = call(tb, f'mandalis/{code}/members/{ub}', 'PATCH',
              {'fields': {'name': S('Joiner'), 'role': S('member'), 'position': I(1)}},
              '?updateMask.fieldPaths=position')
check('B sets its OWN position (jump the queue)', err is None, False)

_, err = call(tb, f'mandalis/{code}/members/{ub}', 'PATCH',
              {'fields': {'role': S('admin')}}, '?updateMask.fieldPaths=role')
check('B promotes ITSELF to admin', err is None, False)

_, err = call(tb, f'mandalis/{code}/members/{ua}', 'PATCH',
              {'fields': {'name': S('Hacked')}}, '?updateMask.fieldPaths=name')
check("B renames the ADMIN's member row", err is None, False)

_, err = call(tb, f'mandalis/{code}', 'PATCH',
              {'fields': {'admins': A([ua, ub])}}, '?updateMask.fieldPaths=admins')
check('B adds itself to the admins list', err is None, False)

_, err = call(tb, f'mandalis/{code}/sessions', 'POST', {'fields': {
    'venueLabel': S('Fake kirtan'), 'status': S('upcoming')}})
check('B creates a session (admin-only)', err is None, False)

_, err = call(tb, f'mandalis/{code}', 'DELETE')
check('B deletes the whole mandali', err is None, False)

# --- admin powers -----------------------------------------------------
sess, err = call(ta, f'mandalis/{code}/sessions', 'POST', {'fields': {
    'venueLabel': S('Hari ko ghar'), 'status': S('upcoming'), 'isMandir': {'booleanValue': False}}})
check('A creates a session', err is None, True)

_, err = call(ta, f'mandalis/{code}/members/{ub}', 'PATCH',
              {'fields': {'position': I(2)}}, '?updateMask.fieldPaths=position')
check("A sets B's position in the line", err is None, True)

_, err = call(tb, f'mandalis/{code}/members/{ub}', 'PATCH',
              {'fields': {'name': S('New Name')}}, '?updateMask.fieldPaths=name')
check('B edits its own name', err is None, True)

# --- the admin invariant ---------------------------------------------
#
# What has to hold is that the mandali always keeps at least one admin.
# An earlier rule enforced something stricter and wrong — that the admin
# writing the change stays an admin — which made handing the group over
# impossible and left mandalis nobody could administer.

_, err = call(ta, f'mandalis/{code}', 'PATCH',
              {'fields': {'admins': A([])}}, '?updateMask.fieldPaths=admins')
check('A empties the admins list (no admin left)', err is None, False)

_, err = call(ta, f'mandalis/{code}/members/{ua}', 'DELETE')
check('the SOLE admin deletes its own member row', err is None, False)

_, err = call(tb, f'mandalis/{code}/members/{ub}', 'DELETE')
check('B leaves the mandali', err is None, True)

_, err = call(tb, f'mandalis/{code}/members/{ub}', 'PATCH', {'fields': {
    'name': S('Joiner again'), 'role': S('member')}})
check('B rejoins after leaving', err is None, True)

# --- handing over -----------------------------------------------------
_, err = call(ta, f'mandalis/{code}', 'PATCH',
              {'fields': {'admins': A([ua, ub])}},
              '?updateMask.fieldPaths=admins')
check('A promotes B to a second admin', err is None, True)

_, err = call(ta, f'mandalis/{code}/members/{ub}', 'PATCH',
              {'fields': {'role': S('admin')}}, '?updateMask.fieldPaths=role')
check("A sets B's role to admin", err is None, True)

sess2, err = call(tb, f'mandalis/{code}/sessions', 'POST', {'fields': {
    'venueLabel': S('B is admin now'), 'status': S('upcoming')}})
check('B, now an admin, creates a session', err is None, True)

_, err = call(ta, f'mandalis/{code}/members/{ua}', 'DELETE')
check('A leaves while B is also admin', err is None, True)

_, err = call(ta, f'mandalis/{code}', 'PATCH',
              {'fields': {'admins': A([ub])}}, '?updateMask.fieldPaths=admins')
check('A hands the mandali over and steps down', err is None, True)

_, err = call(ta, f'mandalis/{code}/sessions', 'POST', {'fields': {
    'venueLabel': S('After stepping down'), 'status': S('upcoming')}})
check('A creates a session after stepping down', err is None, False)

_, err = call(tb, f'mandalis/{code}/members/{ub}', 'DELETE')
check('B, now the sole admin, deletes its own member row', err is None, False)

# --- rsvp -------------------------------------------------------------
# B owns the mandali now and A has stepped down, so re-add A as a member to
# have two people who can answer.
call(tb, f'mandalis/{code}/members/{ua}', 'PATCH', {'fields': {
    'name': S('A again'), 'role': S('member')}})

rsvp = f'mandalis/{code}/sessions/{sess2["name"].rsplit("/", 1)[1]}/rsvps' if sess2 else None
if rsvp:
    _, err = call(tb, f'{rsvp}/{ub}', 'PATCH', {'fields': {
        'status': S('yes'), 'name': S('B')}})
    check('B answers the RSVP for itself', err is None, True)

    _, err = call(tb, f'{rsvp}/{ua}', 'PATCH', {'fields': {
        'status': S('yes'), 'name': S('A')}})
    check("B answers the RSVP on A's behalf", err is None, False)

    _, err = call(ta, f'{rsvp}/{ua}', 'PATCH', {'fields': {
        'status': S('no'), 'name': S('A')}})
    check('A answers for itself', err is None, True)

    _, err = call(ta, f'{rsvp}/{ub}', 'PATCH', {'fields': {
        'status': S('maybe'), 'name': S('A')}})
    check('an answer that is not yes/no', err is None, False)

    _, err = call(ta, f'{rsvp}')
    check('A reads who is coming', err is None, True)

    _, err = call(ta, f'{rsvp}/{ub}', 'DELETE')
    check("A deletes B's answer", err is None, False)

    _, err = call(ta, f'{rsvp}/{ua}', 'DELETE')
    check('A withdraws its own answer', err is None, True)

# --- deleting a mandali that other people are in ----------------------
# The sole admin cannot delete their own member row, which is what stops
# someone stranding the group — but clearing the members subcollection to
# delete the mandali means deleting exactly that row.
_, err = call(tb, f'mandalis/{code}/members/{ub}', 'DELETE')
check('sole admin deletes own row while others remain', err is None, False)

_, err = call(tb, f'mandalis/{code}', 'PATCH',
              {'fields': {'deleting': {'booleanValue': True}}},
              '?updateMask.fieldPaths=deleting')
check('B marks the mandali as being deleted', err is None, True)

_, err = call(tb, f'mandalis/{code}/members/{ua}', 'DELETE')
check('B removes the other member', err is None, True)

_, err = call(tb, f'mandalis/{code}/members/{ub}', 'DELETE')
check('B removes its own row once deleting is set', err is None, True)

_, err = call(ta, f'mandalis/{code}', 'PATCH',
              {'fields': {'deleting': {'booleanValue': True}}},
              '?updateMask.fieldPaths=deleting')
check('a non-admin marks the mandali for deletion', err is None, False)

# --- cleanup ----------------------------------------------------------
# B owns the mandali by this point, so B has to clear it up.
for created in (sess, sess2):
    if created:
        call(tb, '/'.join(created['name'].split('/documents/')[1:]), 'DELETE')
call(tb, f'mandalis/{code}/members/{ub}', 'DELETE')
call(tb, f'mandalis/{code}/members/{ua}', 'DELETE')
call(tb, f'mandalis/{code}', 'DELETE')
gone, err = call(tb, f'mandalis/{code}')
print(f"\ncleanup: test mandali {code} removed = {err == 404}")

print(f"\n{sum(results)}/{len(results)} checks passed")
sys.exit(0 if all(results) else 1)
