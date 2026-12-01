# -*- coding: utf-8 -*-
"""Fetch devotional texts from sa.wikisource.org (CC BY-SA 4.0).

Why Wikisource and not the alternatives:
  * archive.org Nepali bhajan scans are OCR'd with an ENGLISH model, so
    आ came out as "3T" and ह as "H". Shape-based misrecognition is lossy and
    unrecoverable -- the text there is unusable without re-OCR plus a full
    human proofread of every line.
  * sanskritdocuments.org forbids exactly this: "Automated scraping, bulk
    downloading, database extraction, or ingestion of these formatted files
    for external websites, applications, or AI models is strictly prohibited
    without prior written permission." It singles out ad-supported sites.
  * Wikisource is CC BY-SA 4.0, human-proofread against scans, and born-digital
    Unicode. It is the only one of the three we may take in bulk.

Attribution obligation: every imported doc carries source_url and
source_license so the BY half of BY-SA is satisfied per entry.
"""
import json, os, sys, time, urllib.error, urllib.parse, urllib.request

API = "https://sa.wikisource.org/w/api.php"
# Wikimedia's UA policy wants a descriptive agent and a contact-or-purpose.
# Deliberately carries no personal detail about the operator.
UA = "BhajanSangrahaImport/1.0 (CC BY-SA 4.0 text reuse; non-commercial devotional app)"

# Category roots. Subcategories are walked one level deep.
ROOTS = [
    "वर्गः:स्तोत्राणि",
    "वर्गः:स्तोत्रसाहित्यम्",
    "वर्गः:देवीस्तोत्राणि",
    "वर्गः:विष्णुस्तोत्राणि",
    "वर्गः:शिवस्तोत्राणि",
    "वर्गः:भक्तिसाहित्यम्",
    "वर्गः:देवतापूजा",
]


# Wikimedia rate-limits anonymous clients and answers 429 when crowded.
# One request a second, serialised, keeps us under it; the backoff below
# honours Retry-After when we do get told off.
_MIN_INTERVAL = 1.1
_last_call = [0.0]


def _throttle():
    wait = _MIN_INTERVAL - (time.monotonic() - _last_call[0])
    if wait > 0:
        time.sleep(wait)
    _last_call[0] = time.monotonic()


def api(post=False, **params):
    params.setdefault("format", "json")
    params.setdefault("formatversion", "2")
    # maxlag is politeness: back off when the cluster is behind.
    params.setdefault("maxlag", "5")
    body = urllib.parse.urlencode(params).encode()
    # Devanagari titles percent-encode to ~9 bytes a character, so a GET
    # carrying a batch of them overruns the URL length limit and the server
    # answers 414. Batched reads therefore go by POST.
    url = API if post else API + "?" + urllib.parse.urlencode(params)
    for attempt in range(8):
        _throttle()
        req = urllib.request.Request(
            url, data=body if post else None, headers={"User-Agent": UA})
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                d = json.loads(r.read().decode("utf-8"))
        except urllib.error.HTTPError as e:
            # Retry-After is authoritative when present; otherwise back off
            # exponentially rather than hammering a server already saying no.
            delay = 4 * (2 ** attempt)
            ra = e.headers.get("Retry-After") if e.headers else None
            if ra and ra.isdigit():
                delay = max(int(ra), 1)
            print(f"    ! HTTP {e.code} {e.reason}, waiting {delay}s "
                  f"(retry {attempt+1})", file=sys.stderr)
            time.sleep(delay)
            continue
        except Exception as e:
            print(f"    ! {type(e).__name__}: {e}, retry {attempt+1}",
                  file=sys.stderr)
            time.sleep(2 * (attempt + 1))
            continue
        if "error" in d and d["error"].get("code") == "maxlag":
            time.sleep(5 * (attempt + 1))
            continue
        return d
    raise SystemExit("api failed repeatedly")


def members(cat):
    """(pages, subcats) for one category."""
    pages, subs, cont = [], [], None
    while True:
        kw = dict(action="query", list="categorymembers", cmtitle=cat,
                  cmlimit="500", cmtype="page|subcat")
        if cont:
            kw["cmcontinue"] = cont
        d = api(**kw)
        for m in d.get("query", {}).get("categorymembers", []):
            (subs if m["ns"] == 14 else pages).append(m["title"])
        cont = d.get("continue", {}).get("cmcontinue")
        if not cont:
            return pages, subs


def collect_titles():
    seen, out = set(), []
    for root in ROOTS:
        pages, subs = members(root)
        print(f"  {root}: {len(pages)} pages, {len(subs)} subcats", flush=True)
        for sub in subs:
            sp, _ = members(sub)
            print(f"     + {sub}: {len(sp)}")
            pages += sp
        for t in pages:
            if t not in seen:
                seen.add(t)
                out.append(t)
    return out


def fetch_content(titles):
    """Wikitext for each title, 40 at a time."""
    got = {}
    for i in range(0, len(titles), 40):
        chunk = titles[i:i + 40]
        d = api(post=True, action="query", prop="revisions",
                rvprop="content|timestamp", rvslots="main",
                titles="|".join(chunk))
        for p in d.get("query", {}).get("pages", []):
            if "revisions" not in p:
                continue
            got[p["title"]] = p["revisions"][0]["slots"]["main"]["content"]
        print(f"    fetched {min(i+40, len(titles))}/{len(titles)}",
              flush=True)
    return got


if __name__ == "__main__":
    out_dir = sys.argv[1]
    os.makedirs(out_dir, exist_ok=True)
    print("Enumerating categories...")
    titles = collect_titles()
    print(f"\nunique titles: {len(titles)}\nFetching wikitext...")
    content = fetch_content(titles)
    path = os.path.join(out_dir, "raw_wikisource.json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump(content, f, ensure_ascii=False, indent=1)
    print(f"\nwrote {len(content)} pages -> {path}")
