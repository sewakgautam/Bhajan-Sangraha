# -*- coding: utf-8 -*-
"""Repair mechanical ITRANS residue; reject anything still suspect.

Several Wikisource pages were machine-converted from ITRANS and a handful of
characters never made the jump, leaving Latin letters embedded inside
Devanagari words:

    नमोSस्तु      ->  नमोऽस्तु      S  stood for avagraha
    स्wअयं         ->  स्वयं         wa stood for व
    कञ्cअन        ->  कञ्चन         ca stood for च
    छंदःl          ->  छंदः।         l  stood for the danda

Each of those is self-evidencing: the replacement is forced by the ITRANS
scheme, not inferred from context, so applying it cannot invent a reading.

Everything else is left alone and the record is REJECTED rather than
patched. मधुराष्टकम्, for instance, has मधुराधिपतेरखi -- a Latin "i" where
the matra ि belongs, and the word then breaks across a line. Repairing that
means deciding what the verse says, which is the one thing this importer is
not allowed to do.
"""
import re

DEVA = r'ऀ-ॿ'
D = f'[{DEVA}]'
AVAGRAHA = 'ऽ'

# ITRANS consonant + अ (inherent vowel) that survived unconverted.
CONS_PAIRS = [
    ('cअ', 'ंः'),  # replaced below
]

# The ITRANS consonants that show up unconverted, and the Devanagari each
# one stands for. Mechanical: these are the scheme's own definitions.
ITRANS_CONS = {
    'c': '\u091a',   # च
    'w': '\u0935',   # व
    'v': '\u0935',   # व
    'k': '\u0915',   # क
    'g': '\u0917',   # ग
    'j': '\u091c',   # ज
    't': '\u0924',   # त
    'd': '\u0926',   # द
    'n': '\u0928',   # न
    'p': '\u092a',   # प
    'b': '\u092c',   # ब
    'm': '\u092e',   # म
    'y': '\u092f',   # य
    'r': '\u0930',   # र
    'h': '\u0939',   # ह
}

# An unconverted consonant is followed by the independent vowel the
# converter should have folded into it as a matra. अ means the inherent
# vowel, so it contributes no sign at all.
VOWEL_TO_MATRA = {
    '\u0905': '',          # अ  -> inherent
    '\u0906': '\u093e',    # आ  -> ा
    '\u0907': '\u093f',    # इ  -> ि
    '\u0908': '\u0940',    # ई  -> ी
    '\u0909': '\u0941',    # उ  -> ु
    '\u090a': '\u0942',    # ऊ  -> ू
    '\u090f': '\u0947',    # ए  -> े
    '\u0910': '\u0948',    # ऐ  -> ै
    '\u0913': '\u094b',    # ओ  -> ो
    '\u0914': '\u094c',    # औ  -> ौ
}

# consonant+vowel pairs, generated from the two tables above.
PAIRS = []
for _lat, _dev in ITRANS_CONS.items():
    for _vow, _mat in VOWEL_TO_MATRA.items():
        PAIRS.append((_lat + _vow, _dev + _mat))
# A doubled latin consonant is the geminate: cc -> च्च before its vowel.
for _lat, _dev in ITRANS_CONS.items():
    for _vow, _mat in VOWEL_TO_MATRA.items():
        PAIRS.append((_lat + _lat + _vow, _dev + '\u094d' + _dev + _mat))
# Longest first, so "cca" is tried before "ca".
PAIRS.sort(key=lambda x: -len(x[0]))

# The palatal nasal: the converter emitted "Jण्" where ञ् belongs. ञ् is the
# only nasal Sanskrit permits before च/छ/ज/झ, so this is forced too.
PAIRS.insert(0, ('J\u0923\u094d', '\u091e\u094d'))
PAIRS.insert(0, ('J\u0923', '\u091e'))

DANDA_RE = re.compile(rf'(?<=[{DEVA}])(l{{1,2}})(?=\s|$)')

# After repair, any surviving Latin letter touching Devanagari means we do
# not understand the text, and the record is dropped.
RESIDUE = re.compile(rf'[{DEVA}][A-Za-z]|[A-Za-z][{DEVA}]')


def repair(text):
    """Apply only the forced substitutions. Returns (text, notes)."""
    notes = []

    for itrans, deva in PAIRS:
        if itrans in text:
            n = text.count(itrans)
            text = text.replace(itrans, deva)
            notes.append(f'{itrans!r}->{deva!r} x{n}')

    # Avagraha, between Devanagari only.
    for pat, rep, desc in [
        (re.compile(rf'(?<=[{DEVA}])S+(?=[{DEVA}])'), AVAGRAHA, 'S->avagraha'),
        (re.compile(rf'(?<=[{DEVA}])s+(?=[{DEVA}])'), AVAGRAHA, 's->avagraha'),
    ]:
        text, n = pat.subn(rep, text)
        if n:
            notes.append(f'{desc} x{n}')

    # A colon straight after a Devanagari letter is the visarga ः typed on a
    # Latin keyboard: अग्नि: is अग्निः, ऋषि: is ऋषिः. Left alone it survives
    # into the romanization as a literal colon ("sarvadu:khahare"). Skipped
    # when a dash follows, where the colon is real punctuation introducing
    # speech -- उवाच:- , "and he said:-".
    text, n = re.subn(rf'(?<=[{DEVA}]):(?![-\u2014\u2013])', '\u0903', text)
    if n:
        notes.append(f'colon->visarga x{n}')

    # Latin l / ll used for the danda.
    def _danda(m):
        return '।' if len(m.group(1)) == 1 else '॥'
    text, n = DANDA_RE.subn(_danda, text)
    if n:
        notes.append(f'l->danda x{n}')

    return text, notes


def residue(text):
    """Latin still glued to Devanagari after repair -- the tokens at fault."""
    bad = set()
    for line in text.split('\n'):
        for tok in line.split():
            if RESIDUE.search(tok):
                bad.add(tok)
    return sorted(bad)
