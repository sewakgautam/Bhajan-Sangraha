# Bhajan import

Fetches devotional texts from Wikisource (CC BY-SA 4.0) and turns them into
records shaped like the `bhajans` collection. **Uploads nothing** — it ends
at a candidate file for a person to read.

## Why Wikisource

Three sources were assessed:

| Source | Verdict |
|---|---|
| archive.org Nepali bhajan scans | **Unusable.** OCR'd with an English model, so आ became `3T`, ह became `H`, त became `cT`. Shape-based misrecognition is lossy and unrecoverable; needs re-OCR plus a full human proofread of every line. |
| sanskritdocuments.org | **Forbidden.** "Automated scraping, bulk downloading, database extraction, or ingestion of these formatted files for external websites, applications, or AI models is strictly prohibited without prior written permission." It singles out ad-supported sites. Its own FAQ points at `sa.wikisource.org` as the reusable alternative. |
| Wikisource | **Used.** CC BY-SA 4.0, born-digital Unicode, human-proofread against scanned books, and the best entries carry a book name and printed page number. |

`foss-np/sabda` and other GitHub lyric repos were checked too: no licence
file, which means all rights reserved.

Attribution is per record (`source_url`, `source_license`), which is what
the BY half of BY-SA requires.

## Running it

```sh
D=/tmp/bhajan-import
python3 -I fetch_wikisource.py "$D"   # category walk            -> raw_wikisource.json
python3 -I fetch_linked.py     "$D"   # titles only index pages link to
python3 -I fetch_proofread.py  "$D"   # transcluded scans        -> proofread.json
python3 -I build.py            "$D"   # Sanskrit set             -> candidates.json
python3 -I build_nepali.py     "$D"   # Nepali set               -> candidates_nepali.json
python3 -I validate.py         "$D"   # structural check, exits non-zero on problems
python3 -I romanize.py                # romanizer self-test
```

Current yield: **345 Sanskrit** + **10 Nepali**, 103 with a named author,
53 with a printed book and page.

## The two romanization modes, and why only one is shipped

`romanize.py` is **not** `../translit.py`. That one is deliberately lossy
(व→b, श/ष/स→s) so fuzzy comparison can see past spelling variation; using
it for display would print wrong words.

- **`lang='sa'` (shipped).** Sanskrit keeps every inherent vowel, so
  Devanagari→Roman is purely mechanical with no guessing. 31/31 self-tests.
- **`lang='ne'` (not shipped).** Measured against the 78 hand-romanized
  entries already in the collection: **45% word-token agreement.** Nepali
  deletes inherent vowels *inside* words — पहाडको is `pahaadko` not
  `pahaadako`, मन्दिरमा is `mandirma` not `mandiramaa` — and which ones drop
  depends on morphology, not spelling.

So the ten Nepali records ship with `lyrics_roman` empty and
`needs_roman: true`. A Nepali speaker writes those ten by hand.

## What gets rejected, and why that matters

`clean.py` repairs only substitutions the ITRANS scheme forces:

```
नमोSस्तु   -> नमोऽस्तु     S stood for the avagraha
स्wअयं      -> स्वयं        wa stood for व
कञ्cअन     -> कञ्चन        ca stood for च
छंदःl       -> छंदः।        l  stood for the danda
```

Anything else and the record is **dropped**, not patched. मधुराष्टकम् has
`मधुराधिपतेरखi` — a Latin `i` where the matra ि belongs, with the word then
broken across a line. Repairing that means deciding what the verse says,
which this importer must never do. 22 records were repaired; 7 were dropped.

## Known bugs this already caught

Kept here because each was silent and each would have shipped bad text:

1. `<div class="verse"><pre>` blocks were being deleted whole, not just
   their tags, which silently emptied pages like गोविन्दाष्टकम्.
2. The `{{header}}` regex was non-greedy, so on `| title = {{PAGENAME}}` it
   stopped at the *inner* `}}` and leaked `| author = ...` into the lyrics
   of 15 entries. Fixed by brace-matching; also recovered 25 more authors.
3. `first_line` was picking the title banner (`॥ अर्धनारीश्वरस्तोत्रम् ॥`) or
   the opening salutation, which the app shows in listings and uses for
   search — every entry would have looked alike.
4. Batched GETs of Devanagari titles overran the URL length limit (each
   character percent-encodes to ~9 bytes); those reads now go by POST.
5. The same text filed under two title spellings gave byte-identical
   duplicate bodies.
