# -*- coding: utf-8 -*-
"""Assemble import candidates from the fetched Wikisource corpus.

Writes a review file. Uploads nothing: devotional text gets looked at by a
person before it reaches the app.
"""
import json, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wikiparse import verse_lines, header_fields
from romanize import romanize, conventionalize
from clean import repair, residue

LICENSE = "CC BY-SA 4.0"
SRC_SITE = "sa.wikisource.org"

# These texts are shlok and stotra, not bhajan. They belong in their own
# category rather than mixed into the deity categories beside the Nepali
# bhajans: filing 96 Sanskrit Shiva stotras under `shiv` next to 9 Nepali
# Shiva bhajans would make that category useless to browse.
#
# The deity still matters for finding them, so it is kept as its own field
# and in the keywords instead of as the category.
CATEGORY = 'shlok'

# ---------------------------------------------------------------- filters
MIN_LINES = 4
# A Chalisa is 40 verses and Kanakadhara about 21, so 60 lines was cutting
# real sung texts. The litany and commentary cases are caught by title and
# by the prose test below instead of by a blunt line count.
MAX_LINES = 130
# Verse lines are short. Prose at this average is a commentary or a purana
# chapter that slipped past the title filter.
MAX_AVG_LINE = 160

# Litanies and scripture, not bhajans. A thousand-name list is a different
# kind of text and would swamp the collection.
TITLE_REJECT = [
    'सहस्रनाम', 'नामावलि', 'नामावली', 'शब्दकल्पद्रुम', 'कोश', 'कोष',
    'संहिता', 'पुराण', 'भाष्य', 'उपनिषद', 'ब्राह्मण', 'श्रौतसूत्र',
    'व्याख्या', 'टीका', 'अनुक्रमणिका', 'विधिः', 'कल्पलता', 'ग्रन्थ',
    'सप्तशती', 'गीता', 'रामायणम्', 'काव्य', 'शतकम्', 'सहस्री',
    'तन्त्र', 'पिटक', 'धम्मपद', 'वेदपाद', 'प्रबोधसुधाकर',
]
# These are index/navigation pages.
TITLE_REJECT_EXACT_SUFFIX = ['स्तोत्राणि', 'स्तोत्रसाहित्यम्']

# ------------------------------------------------------------- categories
# Checked in order, so the specific wins over the general: Lakshmi before
# Devi, Hanuman before Ram.
DEITY = [
    ('ganesh', ['गणेश', 'गणपति', 'विनायक', 'विघ्न', 'हेरम्ब', 'लम्बोदर',
                'गजानन', 'सिद्धिविनायक', 'ॠणमोचन', 'मोदक']),
    ('hanuman', ['हनुमान', 'हनुमत', 'हनूमान', 'हनुमद', 'आञ्जनेय', 'आंजनेय',
                 'मारुति', 'पञ्चमुख', 'वाडवानल']),
    ('lakshmi', ['लक्ष्मी', 'लक्ष्म्य', 'कनकधारा', 'कनक धारा', 'कमला',
                 'श्रीसूक्त', 'श्री सूक्त', 'धनलक्ष्मी', 'अष्टलक्ष्म']),
    ('surya', ['सूर्य', 'सुर्य', 'आदित्य', 'दिनेश', 'सवित', 'भास्कर',
               'नवग्रह', 'अङ्गारक', 'शनि', 'केत्व', 'चन्द्रवर्णन']),
    ('krishna', ['कृष्ण', 'गोविन्द', 'गोविंद', 'गोपाल', 'मुकुन्द', 'माधव',
                 'राधा', 'मुरारि', 'दामोदर', 'यशोदा', 'वासुदेव', 'मधुराष्टक',
                 'बालमुकुन्द', 'चैतन्य', 'गौरगण', 'वेणु', 'मुरलि', 'व्रज',
                 'मधुसूदन', 'गोकुल', 'नन्दकुमार']),
    ('ram', ['राम', 'रघु', 'सीता', 'जानकी', 'रघुनाथ', 'रघुवीर', 'जटायु',
             'अहल्या', 'एकश्लोकिराम']),
    ('shiv', ['शिव', 'शङ्कर', 'शंकर', 'महादेव', 'रुद्र', 'लिङ्ग', 'लिंग',
              'नटराज', 'नटेश', 'दक्षिणामूर्ति', 'दक्षिणामूर्त', 'भैरव',
              'मृत्युञ्जय', 'गङ्गाधर', 'चन्द्रशेखर', 'चन्द्रमौळ',
              'नीलकण्ठ', 'बिल्व', 'काशी', 'काश्य', 'विश्वनाथ', 'विश्वेश्वर',
              'ताण्डव', 'पशुपत', 'अर्धनारी', 'सदाशिव', 'उमामहेश्वर',
              'ज्योतिर्लिङ्ग', 'अघोर', 'किरात', 'साम्ब', 'अमोघशिव',
              'मल्हारी', 'अष्टमूर्त', 'शैव', 'पार्वतीशङ्कर', 'कौपीन']),
    ('devi', ['देवी', 'देव्य', 'दुर्गा', 'दुर्गास्तुति', 'काली', 'कालीस',
              'पार्वती', 'गौरी', 'गौर्य', 'अम्बा', 'अम्बिका', 'भवानी',
              'भवान्य', 'चण्डी', 'चण्डिका', 'ललिता', 'त्रिपुरसुन्दरी',
              'कामाक्षी', 'कामाक्षि', 'मीनाक्षी', 'शारदा', 'सरस्वत',
              'गायत्री', 'गायत्र', 'अन्नपूर्णा', 'कुमारी', 'छिन्नमस्ता',
              'तारा', 'शक्ति', 'जगदम्ब', 'रेणुका', 'विन्ध्यवासिन',
              'कात्यायन', 'अपराजिता', 'खड्गमाला', 'आद्या', 'अनसूया',
              'उमासहस्र', 'कुण्डलिनी', 'काकिन्य', 'माङ्गल्य', 'तुलजा',
              'नर्मदा', 'गङ्गा', 'यमुना', 'गोदावरी', 'आर्यापञ्चदशी',
              'शाबरी', 'अर्गला', 'कीलक', 'सनातनदेवी', 'आदिमाता',
              'हेमकामाक्षी', 'कल्याणवृष्टि', 'आनन्दलहरी', 'देवीभुजङ्ग',
              'मातृपञ्चक']),
    ('bishnu', ['विष्णु', 'विष्णो', 'नारायण', 'वेङ्कटेश', 'वेंकटेश',
                'व्यंकटेश', 'पाण्डुरङ्ग', 'नृसिंह', 'अच्युत', 'जगन्नाथ',
                'परशुराम', 'वामन', 'गजेन्द्र', 'हरि', 'हर्य', 'पुरुषसूक्त',
                'दत्तात्रेय', 'दत्त', 'सुब्रह्मण्य', 'कार्तिकेय', 'मुरुक',
                'श्रीधर', 'केशव', 'नारायणीय', 'त्रिविक्रम', 'वेदान्त',
                'बालाजि']),
]

AARTI_WORDS = ['आरती', 'आरति', 'आर्ती']


def classify(title, text):
    """Which deity the text addresses."""
    for cat, words in DEITY:
        if any(w in title for w in words):
            return cat
    # Title gave nothing; let the body decide, by weight of mentions.
    best, score = None, 0
    for cat, words in DEITY:
        s = sum(text.count(w) for w in words)
        if s > score:
            best, score = cat, s
    return best if score >= 2 else 'other'


# What kind of text it is, from the word the title ends in. Useful on the
# web side for grouping 345 entries into something navigable.
# Match the CONSONANT CORE, not the standalone word. Sandhi swallows the
# genre word's initial vowel inside a compound: लिङ्गाष्टकम् contains
# "ष्टकम्" but never "अष्टकम्", because गा has absorbed the अ. Matching the
# whole word found 2 ashtakams out of dozens.
_GENRES = [
    ('aarti', ['आरती', 'आरति', 'आर्ती']),
    ('chalisa', ['चालीसा', 'चालिसा', 'चालीस']),
    ('sahasranama', ['सहस्रनाम']),
    ('namavali', ['नामावल', 'नामावलि', 'नामावली']),
    ('kavacham', ['कवच']),
    ('suktam', ['सूक्त']),
    ('mantra', ['मन्त्र', 'मंत्र']),
    ('pancharatnam', ['पञ्चरत्न', 'पंचरत्न']),
    ('bhujangam', ['भुजङ्ग', 'भुजंग']),
    ('ashtakam', ['ष्टकम', 'ष्टक']),
    ('panchakam', ['ञ्चकम', 'ंचकम', 'ञ्चक']),
    ('dashakam', ['दशकम', 'शकम']),
    ('shatkam', ['षट्क']),
    ('hridayam', ['हृदय']),
    ('stuti', ['स्तुति', 'स्तव', 'स्तोत्रस्तु']),
    ('stotram', ['स्तोत्र', 'स्त्रोत्र', 'स्तोत्त्र']),
]


def genre_of(title):
    for g, words in _GENRES:
        if any(w in title for w in words):
            return g
    return 'shlok'


def rejected(title, nlines):
    for suf in TITLE_REJECT_EXACT_SUFFIX:
        if title.endswith(suf):
            return 'index page'
    for w in TITLE_REJECT:
        if w in title:
            return f'litany/scripture ({w})'
    if nlines == 0:
        return 'no verse found'
    if nlines < MIN_LINES:
        return f'too short ({nlines} lines)'
    if nlines > MAX_LINES:
        return f'too long ({nlines} lines)'
    return None


def clean_title(t):
    """Strip the parenthetical edition note Wikisource uses to disambiguate."""
    return re.sub(r'\s*\((?:बृहत्स्तोत्र|.*?अन्तर्गत).*?\)\s*$', '', t).strip()


# Lines that frame a stotra rather than belong to it: the title banner, the
# opening salutation, the closing colophon. The app shows first_line in
# listings and uses it for search, so picking one of these would make every
# entry look alike.
# A frame is the scaffolding printed around a text, and the test for one is
# deliberately narrow. An earlier, looser version treated any short
# "ॐ नमो ... नमः" line as a salutation and so deleted the actual content of
# दत्तमालामन्त्रम् (ॐ नमो महासिद्धाय स्वाहा ।) and दत्तलीला मंत्र -- for a
# mantra, the invocation IS the text. Only these two shapes count:
#
#   1. a banner that repeats the title            ॥ अथ श्री महालक्ष्म्यष्टकम् ॥
#   2. one of a closed list of fixed formulas     ॥ श्रीः ॥ , श्रीगणेशाय नमः
#
# and, at the end only, an इति ... संपूर्णम् colophon.

# Exact formulas, compared after stripping dandas, spaces and punctuation.
_FRAME_EXACT = {
    'श्रीः', 'श्रीगणेशायनमः', 'श्रीगणेशायनमः।', 'हरिःॐ', 'हरिःॐतत्सत्',
    'ॐ', 'अथ', 'श्रीगुरवेनमः', 'श्रीगणपतयेनमः', 'ॐश्रीगणेशायनमः',
    'ॐनमःशिवाय', 'श्रीरामजयरामजयजयराम',
}
_COLOPHON = re.compile(r'इति.*(संपूर्ण|सम्पूर्ण|समाप्त|सिद्ध)')


def _bare(s):
    return re.sub(r'[\u0964\u0965|\s.॰:\-\u2013\u2014()]+', '', s)


def _is_frame(line, title, at_end=False):
    bare = _bare(line)
    tbare = _bare(title)
    if not bare:
        return True
    if bare in _FRAME_EXACT:
        return True
    # A banner repeats the title, possibly with अथ / श्री / इति around it.
    if tbare and len(tbare) > 5:
        stripped = re.sub(r'^(अथ|इति|श्री)+|(संपूर्णम्?|सम्पूर्णम्?|समाप्तम्?)$',
                          '', bare)
        if stripped == tbare or bare == tbare:
            return True
    if at_end and _COLOPHON.search(line):
        return True
    if at_end and bare in ('ॐशान्तिःशान्तिःशान्तिः', 'शुभम्', 'शुभमस्तु'):
        return True
    return False


def strip_frames(lines, title):
    """Drop the title banner / salutation / colophon that top and tail a text.

    A printed stotra opens with ॥ अथ श्री महालक्ष्म्यष्टकम् ॥ and often a
    श्रीगणेशाय नमः ॥ इंद्र उवाच ॥ speaker line, and closes with ॥ इति ... ॥.
    Those are scaffolding around the verse, and in the app they would read
    as the first two lines of the lyrics.

    Only stripped from the two ENDS. A colophon in the middle is left alone,
    because several texts carry one and then continue (बिल्वाष्टकम् closes its
    eight verses and then adds the अष्टबिल्व list).
    """
    out = list(lines)
    removed = []
    while out:
        head = out[0]
        if head.strip() and _is_frame(head, title, at_end=False):
            removed.append(out.pop(0))
            continue
        if not head.strip():
            out.pop(0)
            continue
        break
    while out:
        tail = out[-1]
        if tail.strip() and _is_frame(tail, title, at_end=True):
            removed.append(out.pop())
            continue
        if not tail.strip():
            out.pop()
            continue
        break
    return out, removed


def first_verse_line(body, title):
    """The first line that is actually verse."""
    for ln in body:
        if not _is_frame(ln, title):
            return ln
    return body[0] if body else ''


def keywords(title, cat, author):
    ks = []
    rom = romanize(title).lower()
    for w in re.findall(r'[a-z]{4,}', rom):
        if w not in ks:
            ks.append(w)
    for w in re.findall(r'[ऀ-ॿ]{3,}', title):
        if w not in ks:
            ks.append(w)
    if cat and cat not in ks:
        ks.append(cat)
    return ks[:10]


def build(src_dir):
    raw = json.load(open(os.path.join(src_dir, 'raw_wikisource.json'),
                         encoding='utf-8'))
    pr_path = os.path.join(src_dir, 'proofread.json')
    proof = json.load(open(pr_path, encoding='utf-8')) if os.path.exists(pr_path) else {}
    print(f'corpus: {len(raw)} pages, {len(proof)} of them proofread-transcluded')

    kept, dropped = [], []
    for title, src in raw.items():
        hdr = header_fields(src)
        if title in proof:
            lines = proof[title]['lines']
            scan = proof[title]
        else:
            lines = verse_lines(src)
            scan = None

        body = [x for x in lines if x]
        why = rejected(title, len(body))
        if why:
            dropped.append((title, why, len(body)))
            continue

        avg = sum(len(x) for x in body) / max(len(body), 1)
        if avg > MAX_AVG_LINE:
            dropped.append((title, f'prose (avg line {avg:.0f})', len(body)))
            continue

        deva = '\n'.join(lines).strip()

        # Repair only the forced ITRANS residue; drop the record if any
        # Latin is still glued to Devanagari afterwards, because repairing
        # that would mean deciding what the verse says.
        deva, fixes = repair(deva)
        left = residue(deva)
        if left:
            dropped.append((title, f'unrepairable residue {left[:3]}', len(body)))
            continue
        disp_title = clean_title(title)

        # Take off the title banner and colophon before anything else reads
        # the body, so first_line, n_lines and the lyrics all agree.
        framed, frames = strip_frames(deva.split('\n'), disp_title)
        deva = '\n'.join(framed).strip()
        body = [x for x in deva.split('\n') if x.strip()]
        if len(body) < MIN_LINES:
            dropped.append((title, 'only frame lines', len(body)))
            continue
        deity = classify(title, deva)

        rec = {
            'title_devanagari': disp_title,
            'title_roman': conventionalize(romanize(disp_title,
                                                    title_case=True)),
            'lyrics_devanagari': deva,
            'lyrics_roman': romanize(deva),
            'category': CATEGORY,
            'deity': deity,
            'genre': genre_of(title),
            'first_line_devanagari': first_verse_line(body, disp_title),
            'first_line_roman': romanize(first_verse_line(body, disp_title)),
            'keywords': keywords(disp_title, deity, hdr.get('author', '')),
            'source_author': (hdr.get('author') or '').strip() or None,
            'source_year': (hdr.get('year') or '').strip() or None,
            'source_url': f'https://{SRC_SITE}/wiki/' + title.replace(' ', '_'),
            'source_license': LICENSE,
            'source_site': SRC_SITE,
            'lang': 'sa',
            'n_lines': len(body),
            'repairs': fixes or None,
            'frames_removed': frames or None,
        }
        if scan and scan.get('scan_index'):
            book = re.sub(r'\.(pdf|djvu)$', '', scan['scan_index'])
            rec['source_book'] = book
            if scan.get('scan_pages'):
                rec['source_page_scan'] = scan['scan_pages'][0]
        kept.append(rec)

    # The same text is sometimes filed under two spellings of its title
    # (त्रिपुरसुन्दरीअष्टकम् / श्रीत्रिपुरसुन्दर्यष्टकम्), giving byte-identical
    # bodies. Keep the copy with the most provenance, and failing that the
    # one with the plainer title.
    def _rank(r):
        return (bool(r.get('source_book')), bool(r.get('source_author')),
                -len(r['title_devanagari']))

    # Keyed on the opening rather than the whole body: श्री दत्त अथर्वशीर्ष and
    # दत्ताथर्वशीर्षम् are the same text three characters apart, so an exact
    # full-body key missed them.
    by_body = {}
    for r in kept:
        key = re.sub(r'\s+', '', r['lyrics_devanagari'])[:300]
        cur = by_body.get(key)
        if cur is None or _rank(r) > _rank(cur):
            by_body[key] = r
    merged = [r for r in kept if by_body.get(
        re.sub(r'\s+', '', r['lyrics_devanagari'])[:300]) is r]
    if len(merged) != len(kept):
        for r in kept:
            if r not in merged:
                dropped.append((r['title_devanagari'], 'duplicate body',
                                r['n_lines']))
    kept = merged

    kept.sort(key=lambda r: (r['deity'], r['title_roman']))

    # Titles collide both inside this batch and against the collection
    # already in Firestore (two different Shiva aartis share a name). Tell
    # them apart by author where there is one, and by an ordinal otherwise.
    counts = {}
    for r in kept:
        counts[r['title_devanagari']] = counts.get(r['title_devanagari'], 0) + 1
    for t in list(counts):
        if counts[t] < 2:
            continue
        nth = 0
        for r in kept:
            if r['title_devanagari'] != t:
                continue
            nth += 1
            mark = r['source_author'] or str(nth)
            r['title_devanagari'] = f'{t} ({mark})'
            r['title_roman'] = conventionalize(
                romanize(r['title_devanagari'], title_case=True))
            r['disambiguated'] = True
    return kept, dropped


if __name__ == '__main__':
    src_dir = sys.argv[1]
    kept, dropped = build(src_dir)
    out = os.path.join(src_dir, 'candidates.json')
    with open(out, 'w', encoding='utf-8') as f:
        json.dump(kept, f, ensure_ascii=False, indent=1)

    import collections
    print(f'\nKEPT {len(kept)}   DROPPED {len(dropped)}')
    print(f"\nall filed under category '{CATEGORY}'")
    print('\nby deity:')
    for c, n in sorted(collections.Counter(r['deity'] for r in kept).items(),
                       key=lambda x: -x[1]):
        print(f'   {c:<10} {n}')
    print('\nby genre:')
    for c, n in sorted(collections.Counter(r['genre'] for r in kept).items(),
                       key=lambda x: -x[1]):
        print(f'   {c:<14} {n}')
    print('\nrepaired records:',
          sum(1 for r in kept if r.get('repairs')))
    print('\ndrop reasons:')
    for c, n in collections.Counter(d[1].split('(')[0].strip()
                                    for d in dropped).most_common():
        print(f'   {c:<28} {n}')
    print(f'\nwith a named author : {sum(1 for r in kept if r["source_author"])}')
    print(f'with a printed book : {sum(1 for r in kept if r.get("source_book"))}')
    print(f'\n-> {out}')
