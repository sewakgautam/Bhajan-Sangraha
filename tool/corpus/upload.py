# -*- coding: utf-8 -*-
"""PATCH only the changed fields of the changed bhajans, via Firestore REST."""
import json,sys,urllib.request,urllib.error,datetime
D,TOKEN=sys.argv[1],sys.argv[2]
DRY = '--write' not in sys.argv
PROJ='bhajan-sangraha-pahadilabs'
BASE=f'https://firestore.googleapis.com/v1/projects/{PROJ}/databases/(default)/documents/bhajans'
old=json.load(open(f'{D}/bhajans.json')); new=json.load(open(f'{D}/new_bhajans.json'))
TEXT=['lyrics_devanagari','lyrics_roman','title_devanagari','title_roman',
      'first_line_devanagari','first_line_roman','meaning_devanagari','youtube_url']
now=datetime.datetime.now(datetime.timezone.utc).strftime('%Y-%m-%dT%H:%M:%S.%fZ')
todo=[]
for did in sorted(old, key=lambda x: old[x]['number']):
    diff=[k for k in TEXT if isinstance(new[did].get(k),str) and old[did].get(k)!=new[did].get(k)]
    if diff: todo.append((did,diff))
print(f"{len(todo)} documents to update ({'DRY RUN' if DRY else 'WRITING'})\n")
ok=err=0
for did,diff in todo:
    fields={k:{'stringValue':new[did][k]} for k in diff}
    fields['updated_at']={'timestampValue':now}      # invalidate the app's Hive cache
    mask='&'.join(f'updateMask.fieldPaths={k}' for k in list(diff)+['updated_at'])
    url=f'{BASE}/{did}?{mask}'
    print(f"  {did} #{old[did]['number']:>2}  <- {', '.join(diff)}")
    if DRY: continue
    body=json.dumps({'fields':fields}).encode()
    rq=urllib.request.Request(url,data=body,method='PATCH',
        headers={'Authorization':f'Bearer {TOKEN}','Content-Type':'application/json'})
    try:
        urllib.request.urlopen(rq).read(); ok+=1
    except urllib.error.HTTPError as e:
        err+=1; print(f"      !! {e.code} {e.read().decode()[:200]}")
if not DRY: print(f"\nwrote {ok} documents, {err} failures")
