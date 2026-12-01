# -*- coding: utf-8 -*-
"""CREATE the imported texts as new documents in the `bhajans` collection.

Different job from ../upload.py, which PATCHes fields of documents that
already exist. This one only ever creates, and refuses to touch a document
id that is already there, so it cannot overwrite the existing 78.

Field notes:
  * The Flutter model (lib/models/bhajan.dart) casts number, title_*,
    lyrics_*, category, keywords and first_line_* as NON-NULL, so every one
    of them is always written, empty string included.
  * The ten Nepali entries go up with `is_published: false`. Their
    lyrics_roman is deliberately empty -- see build_nepali.py -- and a live
    entry whose Roman tab renders blank looks like a bug. The security rules
    only serve `is_published == true`, so they sit as drafts until a Nepali
    speaker writes the Roman.
"""
import datetime, json, os, re, sys, time
import urllib.error, urllib.parse, urllib.request

PROJ = 'bhajan-sangraha-pahadilabs'
BASE = (f'https://firestore.googleapis.com/v1/projects/{PROJ}'
        f'/databases/(default)/documents')

DEVA_DIGITS = {chr(0x0966 + i): str(i) for i in range(10)}


def to_int(s):
    """A Devanagari or Latin numeral string as an int, or None."""
    if s is None:
        return None
    t = ''.join(DEVA_DIGITS.get(c, c) for c in str(s))
    m = re.search(r'\d+', t)
    return int(m.group()) if m else None


def sv(s):
    return {'stringValue': s if s is not None else ''}


def fields_for(rec, number, now, published):
    f = {
        'number': {'integerValue': str(number)},
        'title_devanagari': sv(rec['title_devanagari']),
        'title_roman': sv(rec['title_roman']),
        'lyrics_devanagari': sv(rec['lyrics_devanagari']),
        'lyrics_roman': sv(rec.get('lyrics_roman') or ''),
        'first_line_devanagari': sv(rec['first_line_devanagari']),
        'first_line_roman': sv(rec.get('first_line_roman') or ''),
        'category': sv(rec['category']),
        'keywords': {'arrayValue': {'values': [
            sv(k) for k in (rec.get('keywords') or [])]}},
        'is_published': {'booleanValue': bool(published)},
        'updated_at': {'timestampValue': now},
        # Provenance. source_url + source_license are what the CC BY-SA
        # attribution term actually requires, per entry.
        'source_url': sv(rec.get('source_url')),
        'source_license': sv(rec.get('source_license')),
        'source_site': sv(rec.get('source_site')),
        'lang': sv(rec.get('lang') or 'sa'),
    }
    if rec.get('deity'):
        f['deity'] = sv(rec['deity'])
    if rec.get('genre'):
        f['genre'] = sv(rec['genre'])
    if rec.get('source_author'):
        f['source_author'] = sv(rec['source_author'])
    if rec.get('source_book'):
        f['source_book'] = sv(rec['source_book'])
    y = to_int(rec.get('source_year'))
    if y:
        f['source_year'] = sv(str(y))
    pg = to_int(rec.get('source_page_scan'))
    if pg:
        f['source_page'] = {'integerValue': str(pg)}
    if rec.get('needs_roman'):
        f['needs_roman'] = {'booleanValue': True}
    return f


def request(url, token, body=None, method='GET'):
    rq = urllib.request.Request(
        url, data=json.dumps(body).encode() if body is not None else None,
        method=method,
        headers={'Authorization': f'Bearer {token}',
                 'Content-Type': 'application/json'})
    with urllib.request.urlopen(rq, timeout=60) as r:
        return json.loads(r.read().decode() or '{}')


def existing_ids(token):
    ids, start = set(), None
    maxnum = 0
    while True:
        url = f'{BASE}/bhajans?pageSize=300' + (
            f'&pageToken={start}' if start else '')
        d = request(url, token)
        for doc in d.get('documents', []):
            ids.add(doc['name'].rsplit('/', 1)[1])
            n = doc.get('fields', {}).get('number', {}).get('integerValue')
            if n:
                maxnum = max(maxnum, int(n))
        start = d.get('nextPageToken')
        if not start:
            return ids, maxnum


def main():
    src_dir, token = sys.argv[1], sys.argv[2]
    write = '--write' in sys.argv

    sa = json.load(open(os.path.join(src_dir, 'candidates.json'),
                        encoding='utf-8'))
    ne = json.load(open(os.path.join(src_dir, 'candidates_nepali.json'),
                        encoding='utf-8'))

    have, maxnum = existing_ids(token)
    print(f'live collection: {len(have)} docs, highest number {maxnum}')

    now = datetime.datetime.now(datetime.timezone.utc).strftime(
        '%Y-%m-%dT%H:%M:%S.%fZ')

    plan = []
    n = maxnum
    for rec, published in [(r, True) for r in sa] + [(r, False) for r in ne]:
        n += 1
        did = f'bhajan-{n:03d}'
        if did in have:
            print(f'  !! {did} already exists -- refusing to touch it')
            return 1
        plan.append((did, n, rec, published))

    pub = sum(1 for p in plan if p[3])
    print(f'to create: {len(plan)} documents '
          f'(bhajan-{plan[0][1]:03d} .. bhajan-{plan[-1][1]:03d})')
    print(f'  published : {pub}')
    print(f'  drafts    : {len(plan) - pub}  (Nepali, pending Roman)')
    print(f'\n{"WRITING" if write else "DRY RUN -- pass --write to apply"}\n')

    ok = err = 0
    for did, num, rec, published in plan:
        if not write:
            if num <= maxnum + 3 or num > n - 3:
                flag = '' if published else '  [draft]'
                print(f'  {did} #{num:>3} {rec["category"]:<6} '
                      f'{rec["title_devanagari"][:40]}{flag}')
            continue
        url = f'{BASE}/bhajans?documentId={did}'
        try:
            request(url, token,
                    {'fields': fields_for(rec, num, now, published)}, 'POST')
            ok += 1
            if ok % 25 == 0:
                print(f'    created {ok}/{len(plan)}', flush=True)
        except urllib.error.HTTPError as e:
            err += 1
            print(f'    !! {did}: {e.code} {e.read().decode()[:160]}')
            if err > 5:
                print('    too many failures, stopping')
                break
        time.sleep(0.04)

    if write:
        print(f'\ncreated {ok} documents, {err} failures')
    return 1 if err else 0


if __name__ == '__main__':
    raise SystemExit(main())
