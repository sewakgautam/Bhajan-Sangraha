# -*- coding: utf-8 -*-
"""Tightened bhajan content audit: only self-evidencing rules.
Every finding cites corpus evidence or a hard orthography violation."""
import json, re, sys, unicodedata, collections
sys.path.insert(0, sys.argv[1])
import translit as T

D=sys.argv[1]
docs=json.load(open(f'{D}/bhajans.json'))
DEVA=re.compile(r'[ऀ-ॿ]')
VIRAMA='्'; ANUS='ं'; CHANDRA='ँ'
DANDA='।॥'
REFRAIN=re.compile(r'[.…]{3,}')
DEV_DIGITS='०-९'

def words_deva(s):
    """Devanagari words only: no dandas, no digits, no bare punctuation."""
    s=re.sub(f'[{DANDA}{DEV_DIGITS}0-9]',' ',s)
    return [w for w in re.findall(r'[ऀ-ॿ‌‍़]+', s)
            if DEVA.search(w) and re.search(r'[अ-हक़-य़]',w)]
def words_rom(s):
    s=re.sub(r'[|0-9]',' ',s)
    return re.findall(r"[A-Za-z][A-Za-z'’\-]*", s)
def clines(s):
    return [l.strip() for l in (s or '').split('\n')
            if l.strip() and not REFRAIN.search(l)]

def strip_fin_virama(w): return w[:-1] if w.endswith(VIRAMA) else w
def matra_skeleton(w):
    """Word with vowel LENGTH + nasal marks neutralised."""
    w=unicodedata.normalize('NFC',w)
    w=w.replace('ी','ि').replace('ू','ु')   # ी->ि, ू->ु
    w=w.replace('ई','इ').replace('ऊ','उ')   # ई->इ, ऊ->उ
    w=w.replace(ANUS,'').replace(CHANDRA,'')
    return w

issues=collections.defaultdict(list)
def add(c,did,msg,ev=''): issues[c].append((did,msg,ev))

# ---------------- corpus lexicons ----------------
deva_freq=collections.Counter()
for f in docs.values():
    for fld in ('lyrics_devanagari','title_devanagari','first_line_devanagari'):
        if isinstance(f.get(fld),str): deva_freq.update(words_deva(f[fld]))

rom_for_deva=collections.defaultdict(collections.Counter)
aligned_pairs=0
for did,f in docs.items():
    ld,lr=f.get('lyrics_devanagari'),f.get('lyrics_roman')
    if not(isinstance(ld,str) and isinstance(lr,str)): continue
    cd,cr=clines(ld),clines(lr)
    if len(cd)!=len(cr): continue
    for a,b in zip(cd,cr):
        wa,wb=words_deva(a),words_rom(b)
        if len(wa)==len(wb):
            aligned_pairs+=1
            for x,y in zip(wa,wb): rom_for_deva[x][y.lower()]+=1

# ================================================
for did,f in sorted(docs.items(), key=lambda kv: kv[1].get('number',0)):
    tag=f"#{f.get('number'):>2} {did}"
    ld=f.get('lyrics_devanagari') or ''; lr=f.get('lyrics_roman') or ''
    cd,cr=clines(ld),clines(lr)

    # ---- A. hard Devanagari orthography violations ----
    for i,l in enumerate(ld.split('\n'),1):
        for m in re.finditer(r'[ा-ौ]{2,}', l):
            add('A-orth',tag,f"L{i}: two stacked vowel signs {m.group()!r} — impossible spelling",l.strip())
        for m in re.finditer(r'[अ-औ][ा-ौ]', l):
            add('A-orth',tag,f"L{i}: vowel sign attached to an independent vowel {m.group()!r}",l.strip())
        if re.search(ANUS+VIRAMA,l) or re.search(CHANDRA+VIRAMA,l):
            add('A-orth',tag,f"L{i}: nasal mark followed by halanta",l.strip())
        if '‌' in l or '‍' in l:
            add('A-orth',tag,f"L{i}: invisible ZWJ/ZWNJ — breaks search and copy-paste",l.strip())
        if '  ' in l: add('A-orth',tag,f"L{i}: double space",l.strip())
        for m in re.finditer(r'[ऀ-ॿ]\s+[ा-ौँं]', l):
            add('A-orth',tag,f"L{i}: space before a vowel sign — word split in two {m.group()!r}",l.strip())
        for m in re.finditer(r'(?<=\s)(इ|ई|उ|ऊ)(?=\s|$)', l):
            add('A-orth',tag,f"L{i}: orphan vowel letter {m.group()!r} — word broken apart",l.strip())

    # ---- B. word-final halanta the corpus itself contradicts ----
    for w in set(words_deva(ld)):
        if w.endswith(VIRAMA):
            bare=strip_fin_virama(w)
            if deva_freq[bare]>=2 and deva_freq[bare]>deva_freq[w]:
                add('B-halant',tag,
                    f"{w!r} (x{deva_freq[w]}) — corpus writes {bare!r} without halanta (x{deva_freq[bare]})")

    # ---- C. vowel-length / nasal inconsistency for the SAME word, same bhajan ----
    ws=set(words_deva(ld)); groups=collections.defaultdict(set)
    for w in ws: groups[matra_skeleton(w)].add(w)
    for sk,variants in groups.items():
        if len(variants)>1:
            add('C-inconsistent',tag,
                "same word spelled "+" / ".join(repr(v) for v in sorted(variants))+
                " in this bhajan — vowel length differs only")

    # ---- D. Roman line collapse (RHYTHM) ----
    if cd and cr and len(cd)!=len(cr):
        add('D-rhythm',tag,f"{len(cd)} Devanagari lines vs {len(cr)} Roman lines — Roman line breaks lost")
        maxd=max((T.syllables_deva(l) for l in cd), default=0)
        for i,l in enumerate(cr,1):
            sr=T.syllables_roman(l)
            if maxd and sr>maxd*1.6:
                add('D-rhythm-line',tag,
                    f"Roman L{i}: ~{sr} syllables vs longest Devanagari line ~{maxd} — several sung lines merged",l[:100])

    # ---- E. romanization inconsistent with the corpus ----
    if len(cd)==len(cr):
        for a,b in zip(cd,cr):
            wa,wb=words_deva(a),words_rom(b)
            if len(wa)!=len(wb): continue
            for x,y in zip(wa,wb):
                v=rom_for_deva.get(x)
                if not v or len(v)<2: continue
                best,bn=v.most_common(1)[0]; mine=y.lower(); mn=v[mine]
                if mine!=best and bn>=3 and mn<=max(1,bn//3):
                    add('E-rom',tag,f"{x!r} written {y!r} here, but {best!r} in {bn} other places",a)

    # ---- F. true Devanagari<->Roman word drift ----
    if len(cd)==len(cr):
        for a,b in zip(cd,cr):
            wa,wb=words_deva(a),words_rom(b)
            if len(wa)!=len(wb): continue
            for x,y in zip(wa,wb):
                tx=T.translit(x)
                fx,fy=T.fuzz(tx),T.fuzz(y)
                if not fx or not fy: continue
                # absorb y-glide AND nasals (ं/ँ vs m/n/nothing) before judging
                n=lambda s: re.sub(r'[ymn]','',s)
                if n(fx)!=n(fy) and n(fx) not in n(fy) and n(fy) not in n(fx):
                    add('F-drift',tag,f"{x!r} (reads {tx!r}) is romanized {y!r} — not the same word",a)

    # ---- G. punctuation consistency ----
    if cd:
        dl=sum(1 for l in cd if re.search(f'[{DANDA}]\\s*$',l))
        if 0<dl<len(cd):
            add('G-punct',tag,f"{dl}/{len(cd)} Devanagari lines end with a danda — inconsistent")
    if cr:
        pl=sum(1 for l in cr if re.search(r'\|\|?\s*$',l))
        if 0<pl<len(cr):
            add('G-punct',tag,f"{pl}/{len(cr)} Roman lines end with |/|| — inconsistent")

    # ---- H. inline verse numbers in lyric text ----
    for i,l in enumerate(ld.split('\n'),1):
        if re.match(f'^\\s*[{DEV_DIGITS}0-9]+\\s*[.।)]', l):
            add('H-structure',tag,f"L{i}: lyric line begins with an inline verse number",l.strip())

ORDER=[('A-orth','Devanagari orthography — impossible/broken spellings'),
       ('B-halant','Wrong halanta (्), contradicted by the corpus'),
       ('C-inconsistent','Same word spelled two ways in one bhajan'),
       ('D-rhythm','RHYTHM: Roman line breaks lost'),
       ('D-rhythm-line','RHYTHM: merged Roman lines'),
       ('E-rom','Romanization inconsistent with corpus'),
       ('F-drift','Devanagari and Roman are different words'),
       ('G-punct','Inconsistent danda / pipe punctuation'),
       ('H-structure','Inline verse numbers in lyric text')]
mode=sys.argv[2] if len(sys.argv)>2 else 'summary'
print(f"BHAJAN CONTENT AUDIT — {len(docs)} bhajans  (aligned line pairs used for lexicon: {aligned_pairs})")
print("="*78)
tot=0
for c,lab in ORDER:
    r=issues.get(c,[]); tot+=len(r)
    print(f"{len(r):5}  {lab:56} ({len(set(d for d,_,_ in r))} bhajans)")
print("="*78); print(f"{tot:5}  TOTAL")
if mode!='summary':
    for c,lab in ORDER:
        r=issues.get(c,[])
        if not r: continue
        print("\n"+"="*78); print(f"## {lab}  [{c}] — {len(r)} findings"); print("="*78)
        for d,m,ev in r:
            print(f"  [{d}] {m}")
            if ev and mode=='full': print(f"       ↳ {ev}")
json.dump({c:[list(x) for x in issues.get(c,[])] for c,_ in ORDER},
          open(f'{D}/findings2.json','w'),ensure_ascii=False,indent=1)
