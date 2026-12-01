# -*- coding: utf-8 -*-
"""Faithful Devanagari -> practical Roman, for display alongside the script.

This is NOT tools/translit.py. That one is deliberately lossy (व->b,
श/ष/स->s) so that fuzzy comparison can see past spelling variation; using it
for display would print wrong words. This one is faithful and reversible
enough to read and sing from.

Why this can be done reliably for Sanskrit when it cannot for Nepali:
Nepali and Hindi delete the inherent 'a' in ways that depend on morphology
(भक्त -> "bhakt", not "bhakta"), so a correct romanizer needs to know the
word. Sanskrit does not delete it -- every consonant not carrying a virama
is pronounced with its inherent 'a'. That makes the mapping purely
mechanical, with no guessing anywhere in it.

Conventions follow the collection's existing 78 entries rather than academic
IAST, so new entries read like the old ones: no diacritics, आ -> "aa",
छ -> "chh", श/ष -> "sh", ज्ञ -> "gy", क्ष -> "ksh", ऋ -> "ri".
"""
import re
import unicodedata

# Consonants, without the inherent vowel.
CONS = {
    'क': 'k',  'ख': 'kh',  'ग': 'g',  'घ': 'gh',  'ङ': 'n',
    'च': 'ch', 'छ': 'chh', 'ज': 'j',  'झ': 'jh',  'ञ': 'n',
    'ट': 't',  'ठ': 'th',  'ड': 'd',  'ढ': 'dh',  'ण': 'n',
    'त': 't',  'थ': 'th',  'द': 'd',  'ध': 'dh',  'न': 'n',
    'प': 'p',  'फ': 'ph',  'ब': 'b',  'भ': 'bh',  'म': 'm',
    'य': 'y',  'र': 'r',   'ल': 'l',  'व': 'v',
    'श': 'sh', 'ष': 'sh',  'स': 's',  'ह': 'h',
    'ळ': 'l',  'ऴ': 'l',   'ऱ': 'r',
    # nukta forms
    'क़': 'k', 'ख़': 'kh', 'ग़': 'g', 'ज़': 'z', 'ड़': 'r', 'ढ़': 'rh',
    'फ़': 'f', 'य़': 'y',
}

# Independent vowels.
VOW = {
    'अ': 'a', 'आ': 'aa', 'इ': 'i', 'ई': 'i', 'उ': 'u', 'ऊ': 'u',
    'ऋ': 'ri', 'ॠ': 'ri', 'ऌ': 'li', 'ॡ': 'li',
    'ए': 'e', 'ऐ': 'ai', 'ओ': 'o', 'औ': 'au',
    'ऎ': 'e', 'ऒ': 'o', 'ऑ': 'o', 'ऍ': 'e',
}

# Dependent vowel signs (matras).
MAT = {
    'ा': 'aa', 'ि': 'i', 'ी': 'i', 'ु': 'u', 'ू': 'u',
    'ृ': 'ri', 'ॄ': 'ri', 'ॢ': 'li', 'ॣ': 'li',
    'े': 'e', 'ै': 'ai', 'ो': 'o', 'ौ': 'au',
    'ॅ': 'e', 'ॉ': 'o', 'ॆ': 'e', 'ॊ': 'o',
}

VIRAMA, NUKTA = '्', '़'
ANUSVARA, CANDRABINDU, VISARGA = 'ं', 'ँ', 'ः'
AVAGRAHA = 'ऽ'
ZW = '​‌‍﻿'

# Conjuncts whose conventional spelling is not the sum of their parts.
LIGATURES = {
    'क्ष': 'ksh',
    'ज्ञ': 'gy',
    'श्र': 'shr',
    'त्र': 'tr',
    'द्य': 'dy',
    'द्व': 'dv',
    'ह्म': 'hm',
    'ह्य': 'hy',
}

LABIAL = set('पफबभम')

DIGITS = {chr(0x0966 + i): str(i) for i in range(10)}

PUNCT = {'।': '|', '॥': '||', 'ॐ': 'Om', 'ऽ': "'", '॰': '.'}

_DEVA_RE = re.compile(r'[ऀ-ॿ]')


def _is_cons(ch):
    return ch in CONS


# Written-out forms of the pranava. Spelling these as the algorithm would
# ("Oma") is wrong in the one word every reader knows by sight.
WHOLE_WORD = {
    'ओम': 'Om', 'ओम्': 'Om', 'ओ३म्': 'Om', 'ॐ': 'Om', 'ओंकार': 'Omkaara',
}


def romanize_word(w, lang='sa'):
    """One whitespace-delimited token."""
    stripped = w.strip('\u0964\u0965|.,;:!?()[]')
    if stripped in WHOLE_WORD:
        return w.replace(stripped, WHOLE_WORD[stripped])
    out = []
    i, n = 0, len(w)
    while i < n:
        ch = w[i]

        if ch in ZW:
            i += 1
            continue

        if ch in PUNCT:
            out.append(PUNCT[ch])
            i += 1
            continue

        if ch in DIGITS:
            out.append(DIGITS[ch])
            i += 1
            continue

        # Multi-character ligatures take precedence over the generic path.
        hit = None
        for lig, rom in LIGATURES.items():
            if w.startswith(lig, i):
                hit = (lig, rom)
                break
        if hit:
            lig, rom = hit
            out.append(rom)
            i += len(lig)
            # The ligature ends on a consonant, so it still needs its vowel.
            i = _vowel_after(w, i, out)
            continue

        if _is_cons(ch):
            out.append(CONS[ch])
            i += 1
            if i < n and w[i] == NUKTA:
                i += 1
            i = _vowel_after(w, i, out)
            continue

        if ch in VOW:
            out.append(VOW[ch])
            i += 1
            i = _nasal_after(w, i, out)
            continue

        if ch in (ANUSVARA, CANDRABINDU):
            out.append('n')
            i += 1
            continue
        if ch == VISARGA:
            out.append('h')
            i += 1
            continue
        if ch in (AVAGRAHA, VIRAMA, NUKTA):
            i += 1
            continue

        out.append(ch)
        i += 1

    s = ''.join(out)
    if lang == 'ne':
        s = _deschwa(s, w)
    return s


# Nepali drops the word-final inherent vowel that Sanskrit keeps: राम is
# "Ram", देश is "desh". The rule applies only where the Devanagari did not
# write the vowel itself -- a final ा/ी/ो and friends stay, and so does a
# vowel the halanta already removed. It is applied to the END of a word
# only; medial schwa deletion is genuinely ambiguous and is left alone.
_FINAL_VOWEL_SIGNS = set('\u093e\u093f\u0940\u0941\u0942\u0943\u0947'
                         '\u0948\u094b\u094c\u0902\u0901\u0903\u094d')


def _deschwa(rom, deva):
    tail = deva.rstrip('\u0964\u0965|.,;:!?()[]\'"')
    if not tail:
        return rom
    # Only when the Devanagari ends in a bare consonant (its inherent vowel
    # unwritten) does the romanization have a trailing "a" to drop.
    if tail[-1] in _FINAL_VOWEL_SIGNS:
        return rom
    if tail[-1] not in CONS:
        return rom
    idx = len(rom.rstrip('\u0964\u0965|.,;:!?()[]\'"'))
    head, punct = rom[:idx], rom[idx:]
    if head.endswith('a') and len(head) > 2:
        head = head[:-1]
    return head + punct


def _vowel_after(w, i, out):
    """Resolve the vowel that follows a consonant at position i."""
    n = len(w)
    if i < n and w[i] == VIRAMA:
        # Bare consonant: no vowel at all.
        return i + 1
    if i < n and w[i] in MAT:
        out.append(MAT[w[i]])
        i += 1
    else:
        out.append('a')          # Sanskrit keeps the inherent vowel
    return _nasal_after(w, i, out)


def _nasal_after(w, i, out):
    """Anusvara / candrabindu / visarga trailing a vowel."""
    n = len(w)
    while i < n and w[i] in (ANUSVARA, CANDRABINDU, VISARGA):
        if w[i] == VISARGA:
            out.append('h')
        else:
            # Anusvara is 'm' before a labial and at the end of a word
            # (परमानन्दम्-type endings), 'n' elsewhere.
            nxt = None
            for j in range(i + 1, n):
                if _is_cons(w[j]):
                    nxt = w[j]
                    break
            out.append('m' if (nxt in LABIAL or nxt is None) else 'n')
        i += 1
    return i


def romanize(text, title_case=False, lang='sa'):
    """Romanize a block of Devanagari, preserving line structure.

    lang='sa' keeps every inherent vowel, which is right for Sanskrit.
    lang='ne' drops the word-final one, which is right for Nepali.
    """
    text = unicodedata.normalize('NFC', text)
    lines = []
    for line in text.split('\n'):
        words = []
        for tok in re.split(r'(\s+)', line):
            if not tok or tok.isspace():
                words.append(tok)
                continue
            words.append(romanize_word(tok, lang))
        s = ''.join(words)
        s = re.sub(r'[ \t]+', ' ', s).strip()
        if s:
            if title_case:
                s = ' '.join(x[:1].upper() + x[1:] if x else x
                             for x in s.split(' '))
            else:
                s = s[:1].upper() + s[1:]
        lines.append(s)
    return '\n'.join(lines)


def has_devanagari(s):
    return bool(_DEVA_RE.search(s))


# Titles are what people type into Google, and nobody searches for
# "Shivataandavastotram". Lyrics stay faithful; titles get the spelling the
# world actually uses. Applied longest-first so "Mahaalakshmi" wins over
# "Lakshmi".
CONVENTIONAL = {
    'Shivataandava': 'Shiva Tandava', 'Taandava': 'Tandava',
    'Mahaalakshmi': 'Mahalakshmi', 'Lakshmi': 'Lakshmi',
    'Raamaayana': 'Ramayana', 'Raamarakshaa': 'Rama Raksha',
    'Raama': 'Rama', 'Hanumaan': 'Hanuman', 'Aanjaneya': 'Anjaneya',
    'Bhagavaan': 'Bhagavan', 'Bhagavad': 'Bhagavad',
    'Gaayatri': 'Gayatri', 'Durgaa': 'Durga', 'Kaali': 'Kali',
    'Paarvati': 'Parvati', 'Saraswati': 'Saraswati',
    'Sarasvati': 'Saraswati', 'Naaraayana': 'Narayana',
    'Daamodara': 'Damodara', 'Govindaa': 'Govinda',
    'Mahaadeva': 'Mahadeva', 'Shankaraa': 'Shankara',
    'Chaalisaa': 'Chalisa', 'Chaaliisaa': 'Chalisa',
    'Sahasranaama': 'Sahasranama', 'Naamaavali': 'Namavali',
    'Ashtottarashata': 'Ashtottarashata',
    'Stotram': 'Stotram', 'Stotra': 'Stotra', 'Stuti': 'Stuti',
    'Ashtakam': 'Ashtakam', 'Aarati': 'Aarati', 'Aarti': 'Aarti',
    'Kavacham': 'Kavacham', 'Suuktam': 'Suktam', 'Suukta': 'Sukta',
    'Panchakam': 'Panchakam', 'Pancharatnam': 'Pancharatnam',
    'Bhujangam': 'Bhujangam', 'Gangaa': 'Ganga',
    'Annapuurnaa': 'Annapurna', 'Kanakadhaaraa': 'Kanakadhara',
    'Madhuraashtakam': 'Madhurashtakam', 'Lingaashtakam': 'Lingashtakam',
    'Rudraashtakam': 'Rudrashtakam', 'Bilvaashtakam': 'Bilvashtakam',
    'Subrahmanya': 'Subrahmanya', 'Dattaatreya': 'Dattatreya',
    'Venkatesha': 'Venkatesha', 'Vishnu': 'Vishnu', 'Ganapati': 'Ganapati',
    'Ganesha': 'Ganesha', 'Krishna': 'Krishna', 'Shiva': 'Shiva',
    'Aaditya': 'Aditya', 'Suurya': 'Surya', 'Nrisimha': 'Narasimha',
}


# Sanskrit titles are single compounds -- Shivataandavastotram. Split the
# genre word off the end so the title reads, and so it matches what people
# actually search for ("Shiva Tandava Stotram").
SUFFIXES = [
    'stotram', 'stotra', 'ashtakam', 'ashtottarashatanamastotram',
    'kavacham', 'kavacha', 'panchakam', 'pancharatnam', 'pancharatna',
    'bhujangam', 'ashtottaram', 'namavali', 'namavalih', 'sahasranama',
    'chalisa', 'stavah', 'stavam', 'stava', 'stutih', 'stuti', 'suktam',
    'sukta', 'mantrah', 'mantra', 'gita', 'dashakam', 'shatakam',
    'mangalam', 'aarati', 'aarti', 'lahari', 'manjari', 'dipika',
    'prarthana', 'vandana', 'bhajanavalih', 'bhajanavali',
]


# Honorific and deity stems that start a compound. Peeling these apart is
# what turns "Shrimahaalakshmyashtakam" into something a person would type.
PREFIXES = ['shri', 'sri', 'om']
STEMS = [
    'mahaalakshmy', 'mahaalakshmi', 'mahaaganesha', 'mahaadeva',
    'lakshmy', 'lakshmi', 'ganesha', 'ganapaty', 'ganapati', 'vinaayaka',
    'krishna', 'govinda', 'gopaala', 'raadhaa', 'maadhava', 'muraari',
    'daamodara', 'raama', 'raghunaatha', 'siitaa', 'hanumat', 'hanumaan',
    'aanjaneya', 'shiva', 'shankara', 'rudra', 'linga', 'bhairava',
    'dakshinaamuurti', 'vishnu', 'naaraayana', 'venkatesha', 'nrisimha',
    'durgaa', 'kaali', 'gauri', 'bhavaani', 'lalitaa', 'gaayatri',
    'sarasvati', 'annapuurnaa', 'suurya', 'aaditya', 'dattaatreya',
    'subrahmanya', 'kaartikeya', 'ganga', 'gangaa', 'kanakadhaaraa',
]


def _split_stems(word):
    """Peel a leading honorific and one deity stem off a compound."""
    parts = []
    low = word.lower()
    guard = 0
    while guard < 3:
        guard += 1
        for group in (PREFIXES, STEMS):
            for st in sorted(group, key=len, reverse=True):
                if low.startswith(st) and len(low) > len(st) + 2:
                    parts.append(word[:len(st)])
                    word = word[len(st):]
                    low = word.lower()
                    break
            else:
                continue
            break
        else:
            break
    parts.append(word)
    return ' '.join(p for p in parts if p)


def _split_suffix(word):
    """Peel one trailing genre word off a compound, longest match first."""
    low = word.lower()
    for suf in sorted(SUFFIXES, key=len, reverse=True):
        # Needs something left in front, or we have only split off the word
        # that the title already was.
        if low.endswith(suf) and len(low) > len(suf) + 2:
            head = word[:len(word) - len(suf)]
            tail = word[len(word) - len(suf):]
            return f'{head} {tail[:1].upper()}{tail[1:]}'
    return word


def conventionalize(s):
    """Nudge a romanized title toward its familiar, searchable spelling."""
    s = ' '.join(_split_stems(w) for w in s.split())
    s = ' '.join(_split_suffix(w) for w in s.split())
    for k in sorted(CONVENTIONAL, key=len, reverse=True):
        v = CONVENTIONAL[k]
        if k != v:
            s = re.sub(k, v, s, flags=re.I)
    s = re.sub(r'\s+', ' ', s).strip()
    out = []
    for w in s.split(' '):
        if not w:
            continue
        # A substitution can leave a capital mid-word (NaamaRamayanam);
        # only the first letter should be upper.
        out.append(w[:1].upper() + w[1:])
    return ' '.join(out)


# --------------------------------------------------------------- self-test
TESTS = [
    ('शिव', 'Shiva'),
    ('कृष्ण', 'Krishna'),
    ('गणेश', 'Ganesha'),
    # Faithful, not anglicised: these carry ा, a long vowel, and a Sanskrit
    # stotra is chanted that way. "Rama"/"Hanuman" are English conventions
    # and belong in titles (see CONVENTIONAL), not in sung lines.
    ('हनुमान्', 'Hanumaan'),
    ('राम', 'Raama'),
    ('लक्ष्मी', 'Lakshmi'),
    ('विष्णु', 'Vishnu'),
    ('सरस्वती', 'Sarasvati'),
    ('दुर्गा', 'Durgaa'),
    ('भगवान्', 'Bhagavaan'),
    ('नमः', 'Namah'),
    ('शिवाय', 'Shivaaya'),
    ('ॐ', 'Om'),
    ('ज्ञान', 'Gyaana'),
    ('क्षेत्र', 'Kshetra'),
    ('शान्ति', 'Shaanti'),
    ('आरती', 'Aarati'),
    ('भजन', 'Bhajana'),
    ('स्तोत्रम्', 'Stotram'),
    ('अष्टकम्', 'Ashtakam'),
    ('परमानन्दम्', 'Paramaanandam'),
    ('गोविन्दं', 'Govindam'),
    ('सत्यं', 'Satyam'),
    ('त्रिनेत्रं', 'Trinetram'),
    ('शङ्कर', 'Shankara'),
    ('महादेव', 'Mahaadeva'),
    ('जय', 'Jaya'),
    ('हरे', 'Hare'),
    ('मुरारे', 'Muraare'),
    ('१', '1'),
    ('॥', '||'),
]

if __name__ == '__main__':
    bad = 0
    for src, want in TESTS:
        got = romanize(src)
        flag = 'ok ' if got == want else 'FAIL'
        if got != want:
            bad += 1
        print(f'  {flag} {src:<14} -> {got:<18} (want {want})')
    print(f'\n{len(TESTS) - bad}/{len(TESTS)} passed')
    raise SystemExit(1 if bad else 0)
