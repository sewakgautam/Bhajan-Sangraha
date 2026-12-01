# -*- coding: utf-8 -*-
"""The Nepali-language devotional pages on wikisource.org (CC BY-SA 4.0).

Only ten of these exist, but they are the real article: Nepali-language
bhajan and stuti by named, long-dead poets -- Bhanubhakta Acharya, Lekhanath
Paudyal, Gyandil Das, Motiram Bhatta, Chakrapani Chalise.

The Devanagari is shipped as-is. The Roman is NOT.

Measured against the 78 hand-romanized entries already in the collection,
the mechanical romanizer agrees with the human one on 45% of word tokens.
The gap is medial schwa deletion, which Nepali does and Sanskrit does not:
पहाडको is "pahaadko", not "pahaadako"; मन्दिरमा is "mandirma", not
"mandiramaa". Which inherent vowels drop depends on the word's morphology,
not on its spelling, so no mechanical rule gets it right. A Nepali speaker
has to write these ten, and that is a half-hour of work for someone who
knows the language.

So `lyrics_roman` is left empty here and `needs_roman` is set, rather than
filled with something that would read wrong to every user of the app.
"""
import json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wikiparse import verse_lines, header_fields
from romanize import romanize, conventionalize
from clean import repair, residue

SRC_SITE = 'wikisource.org'
LICENSE = 'CC BY-SA 4.0'

# Hand-assigned, because ten entries do not need a classifier and these are
# literary texts whose subject is not always in the title.
CATEGORY = {
    'भक्तमाला': 'ram',
    'ख्वामित् यस् गिरिधारिले': 'krishna',
    'रामगीता': 'ram',
    'रोज् रोज् दर्शन पाउँछू': 'other',
    'झ्याउरे भजन': 'other',
    'टुङ्ना भजन': 'ram',
    'यता हेर्यो यतै मेरा नजर्मा राम प्यारा छन्': 'ram',
    'प्राभातिक प्रवोध': 'other',
    'ईश्वर-स्तुति': 'other',
    'पतित-पावनी श्री गङ्गाजीको झाँकी': 'devi',
}


def main(src_dir):
    raw = json.load(open(os.path.join(src_dir, 'ne_raw.json'),
                         encoding='utf-8'))
    out = []
    for p in raw['query']['pages']:
        if 'revisions' not in p:
            print(f'  missing: {p["title"]}')
            continue
        title = p['title']
        src = p['revisions'][0]['slots']['main']['content']
        hdr = header_fields(src)
        lines = verse_lines(src)
        deva = '\n'.join(lines).strip()
        deva, fixes = repair(deva)
        left = residue(deva)
        if left:
            print(f'  rejected {title}: residue {left[:3]}')
            continue
        body = [x for x in deva.split('\n') if x.strip()]
        out.append({
            'title_devanagari': title,
            # The title is short enough that a reader can check it at a
            # glance, so a machine romanization is acceptable here where it
            # is not for the lyrics.
            'title_roman': conventionalize(romanize(title, title_case=True,
                                                    lang='ne')),
            'lyrics_devanagari': deva,
            'lyrics_roman': '',
            'needs_roman': True,
            'category': CATEGORY.get(title, 'other'),
            'first_line_devanagari': body[0] if body else '',
            'first_line_roman': '',
            'source_author': (hdr.get('author') or '').strip() or None,
            'source_year': (hdr.get('year') or '').strip() or None,
            'source_url': f'https://{SRC_SITE}/wiki/' + title.replace(' ', '_'),
            'source_license': LICENSE,
            'source_site': SRC_SITE,
            'lang': 'ne',
            'n_lines': len(body),
            'repairs': fixes or None,
        })
    dest = os.path.join(src_dir, 'candidates_nepali.json')
    with open(dest, 'w', encoding='utf-8') as f:
        json.dump(out, f, ensure_ascii=False, indent=1)
    print(f'\n{len(out)} Nepali entries -> {dest}')
    for r in out:
        print(f'   {r["n_lines"]:>4} lines  {r["category"]:<8} '
              f'{r["source_author"] or "-":<20} {r["title_devanagari"]}')


if __name__ == '__main__':
    main(sys.argv[1])
