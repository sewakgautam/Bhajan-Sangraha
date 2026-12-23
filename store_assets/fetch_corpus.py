#!/usr/bin/env python3
"""READ-ONLY snapshot of the app's public, published content.

Uses unauthenticated Firestore REST reads, i.e. exactly what the security
rules already let any install read. It never writes. Output:
store_assets/seed/corpus.json (git-ignored).
"""
import json, os, urllib.request

BASE = ("https://firestore.googleapis.com/v1/projects/bhajan-sangraha-pahadilabs"
        "/databases/(default)/documents:runQuery")
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "seed", "corpus.json")
COLLECTIONS = {"bhajans": "is_published", "shloks": "is_published",
               "gita_quotes": "is_active", "categories": None}


def plain(v):
    (kind, x), = v.items()
    if kind == "integerValue": return int(x)
    if kind == "nullValue": return None
    if kind == "arrayValue": return [plain(i) for i in x.get("values", [])]
    if kind == "mapValue": return {k: plain(i) for k, i in x.get("fields", {}).items()}
    return x


def fetch(name, flag):
    q = {"from": [{"collectionId": name}]}
    if flag:
        q["where"] = {"fieldFilter": {"field": {"fieldPath": flag}, "op": "EQUAL",
                                      "value": {"booleanValue": True}}}
    req = urllib.request.Request(BASE, json.dumps({"structuredQuery": q}).encode(),
                                 {"content-type": "application/json"})
    rows = json.load(urllib.request.urlopen(req, timeout=120))
    return [{"id": r["document"]["name"].rsplit("/", 1)[1],
             **{k: plain(v) for k, v in r["document"].get("fields", {}).items()}}
            for r in rows if "document" in r]


data = {n: fetch(n, f) for n, f in COLLECTIONS.items()}
os.makedirs(os.path.dirname(OUT), exist_ok=True)
json.dump(data, open(OUT, "w"), ensure_ascii=False)
print({k: len(v) for k, v in data.items()})
