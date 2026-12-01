# -*- coding: utf-8 -*-
"""Build the fixed corpus. Dry-run by default: writes new_bhajans.json + a diff."""
import json,re,sys,collections,unicodedata
D=sys.argv[1]; sys.path.insert(0,D)
import fixes as F
docs=json.load(open(f'{D}/bhajans.json'))
DANDA='।॥'; REFRAIN=re.compile(r'[.…]{3,}')


import translit as _T
REFLOW_FAILED=[]
def verify_reflow(deva, roman):
    """Judge ALIGNMENT only. An isolated misspelt word must not veto a reflow,
    so score every line and require a clear majority to line up."""
    nz=lambda x: re.sub(r'[ymn]','',_T.fuzz(x))
    def dw(a):
        w=re.findall(r'[\u0900-\u097F\u093c]+',re.sub(f'[{DANDA}\u0966-\u096f0-9]',' ',a))
        return [x for x in w if re.search(r'[\u0905-\u0939]',x)]
    def rw(b): return re.findall(r"[A-Za-z][A-Za-z'\u2019\-]*",re.sub(r'[|0-9]',' ',b))
    dl=[l.strip() for l in deva.split('\n') if l.strip() and not REFRAIN.search(l)]
    rl=[l.strip() for l in roman.split('\n') if l.strip() and not REFRAIN.search(l)]
    if len(dl)!=len(rl): return False,f"line counts differ ({len(dl)} vs {len(rl)})"
    good=0; bad=[]
    for i,(a,b) in enumerate(zip(dl,rl),1):
        wa,wb=dw(a),rw(b)
        if not wa or not wb: bad.append(f"L{i} empty"); continue
        hit=0; tot=0
        for di,ri in ((0,0),(-1,-1)):
            fa,fb=nz(_T.translit(wa[di])),nz(wb[ri])
            if not fa or not fb: continue
            tot+=1
            if fa==fb or fa in fb or fb in fa: hit+=1
        if tot and hit==tot: good+=1
        elif tot: bad.append(f"L{i}({wa[0]!r}/{wb[0]!r})")
    rate=good/len(dl) if dl else 0
    if rate>=0.75: return True,f"{good}/{len(dl)} lines aligned"
    return False,f"only {good}/{len(dl)} lines aligned: "+", ".join(bad[:4])

def sub_words(text, table, deva):
    """Whole-word replacement, preserving all surrounding punctuation."""
    pat = r'[ऀ-ॿ़]+' if deva else r"[A-Za-zñṇ][A-Za-zñṇ'’\-]*"
    hits=collections.Counter()
    def r(m):
        w=m.group()
        if w in table: hits[(w,table[w])]+=1; return table[w]
        return w
    return re.sub(pat, r, text), hits

def reflow(deva, roman):
    """Re-split collapsed Roman text onto the Devanagari line structure."""
    dlines=deva.split('\n')
    # build the word pool from CONTENT lines only -- refrain marker lines are
    # restored separately and must not be consumed by the content lines
    rwords=re.findall(r"\S+", '\n'.join(l for l in roman.split('\n')
                                        if l.strip() and not REFRAIN.search(l)))
    # how many roman words each devanagari line should take
    out=[]; i=0
    for dl in dlines:
        s=dl.strip()
        if not s: out.append(''); continue
        if REFRAIN.search(s):
            # refrain marker line: take the matching refrain line from roman if present
            out.append(None); continue
        n=len(re.findall(r'[ऀ-ॿ़]+',
              re.sub(f'[{DANDA}०-९0-9]',' ',s)))
        n=max(n,1)
        out.append(' '.join(rwords[i:i+n])); i+=n
    # distribute any leftover onto the last content line
    if i<len(rwords):
        for k in range(len(out)-1,-1,-1):
            if out[k]: out[k]=out[k]+' '+' '.join(rwords[i:]); break
    # restore refrain lines from the original roman refrains, in order
    refs=[l.strip() for l in roman.split('\n') if REFRAIN.search(l)]
    ri=0
    for k,v in enumerate(out):
        if v is None:
            out[k]=refs[ri] if ri<len(refs) else '...'
            ri+=1
    return '\n'.join(out), len(rwords), i

new={}; allhits=collections.Counter(); changed=collections.defaultdict(list)
for did,f in docs.items():
    g=dict(f); 
    ld=f.get('lyrics_devanagari') or ''; lr=f.get('lyrics_roman') or ''

    # 1. mechanical cleanups
    for k in ('lyrics_devanagari','title_devanagari','first_line_devanagari','meaning_devanagari'):
        if isinstance(g.get(k),str):
            v=g[k]
            v=v.replace('‌','').replace('‍','')       # invisible joiners
            v=unicodedata.normalize('NFC',v)
            v=re.sub(r'[ \t]{2,}',' ',v)                        # double spaces
            v=re.sub(r'([ऀ-ॿ])\s+([ा-ौँं])',r'\1\2',v)  # split words
            # rejoin a split-off vowel. If the stem already ends in a vowel sign
            # we must attach the INDEPENDENT letter (झुका + इ -> झुकाई), because a
            # second matra on the same akshara (झुकाि) is not a valid spelling.
            def _rejoin(m):
                stem,vow=m.group(1),m.group(2)
                if stem[-1] in '\u093e\u093f\u0940\u0941\u0942\u0947\u0948\u094b\u094c':
                    return stem+{'इ':'ई','ई':'ई','उ':'ऊ','ऊ':'ऊ'}[vow]
                return stem+{'इ':'ि','ई':'ी','उ':'ु','ऊ':'ू'}[vow]
            v=re.sub(r'(\S)\s+(इ|ई|उ|ऊ)(?=\s|$)', _rejoin, v)
            v=re.sub(r'([ा-ौ])\1+',lambda m:m.group(1),v)   # stacked matras
            v=re.sub(r'ा{2,}','ा',v)
            if v!=g[k]: changed[did].append(f"mechanical cleanup in {k}")
            g[k]=v

    # 2. curated Devanagari spelling fixes
    for k in ('lyrics_devanagari','title_devanagari','first_line_devanagari','meaning_devanagari'):
        if isinstance(g.get(k),str):
            v,h=sub_words(g[k],F.DEVA_WORD,True)
            if h:
                allhits.update(h); g[k]=v
                changed[did].append(f"{k}: "+", ".join(f"{a}->{b}×{c}" for (a,b),c in h.items()))

    # 3. Roman fixes
    for k in ('lyrics_roman','title_roman','first_line_roman'):
        if isinstance(g.get(k),str):
            v=g[k]
            for a,b in F.ROMAN_LINE.items(): v=v.replace(a,b)
            v,h=sub_words(v,F.ROMAN_WORD,False)
            if h:
                allhits.update(h)
                changed[did].append(f"{k}: "+", ".join(f"{a}->{b}×{c}" for (a,b),c in h.items()))
            if v!=g[k]: g[k]=v

    # 4. restore lost Roman line breaks
    if did in F.REFLOW:
        nd=len([l for l in g['lyrics_devanagari'].split('\n') if l.strip()])
        nr=len([l for l in g['lyrics_roman'].split('\n') if l.strip()])
        if nd!=nr:
            rv,tot,used=reflow(g['lyrics_devanagari'],g['lyrics_roman'])
            ok,why=verify_reflow(g['lyrics_devanagari'],rv)
            if ok:
                g['lyrics_roman']=rv
                changed[did].append(f"RHYTHM: reflowed Roman {nr} -> "
                    f"{len([l for l in rv.split(chr(10)) if l.strip()])} lines to match Devanagari ({nd}), "
                    f"verified: {why}")
            else:
                REFLOW_FAILED.append((did,f"{why} (pool {tot} vs needed {used})"))

    # 5. bad youtube url
    if did in F.BAD_YOUTUBE:
        bad,good=F.BAD_YOUTUBE[did]
        if g.get('youtube_url')==bad:
            g['youtube_url']=good; changed[did].append(f"youtube_url: music.youtube.com -> www.youtube.com")

    # 6. keep first_line fields in step with the lyrics
    for lk,fk in (('lyrics_devanagari','first_line_devanagari'),('lyrics_roman','first_line_roman')):
        ls=[l.strip() for l in (g.get(lk) or '').split('\n') if l.strip()]
        if ls:
            real=re.sub(r'^\s*[०-९0-9]+\s*[.।)]\s*','',ls[0]).strip()
            if g.get(fk) and g[fk].strip()!=real:
                g[fk]=real; changed[did].append(f"{fk} resynced to the first lyric line")
    new[did]=g

json.dump(new,open(f'{D}/new_bhajans.json','w'),ensure_ascii=False,indent=1)
print(f"BHAJANS TOUCHED: {len(changed)} / {len(docs)}\n")
print("### Replacement counts ###")
for (a,b),c in allhits.most_common():
    print(f"  {c:>3}×  {a}  ->  {b}")
print(f"\n### Per-bhajan changes ###")
for did in sorted(changed, key=lambda x:docs[x]['number']):
    print(f"\n[{did} #{docs[did]['number']}] {docs[did]['title_devanagari']}")
    for c in changed[did]: print(f"    - {c}")
print("\n### REFLOW REFUSED ###")
for d,w in REFLOW_FAILED: print(f"  {d}: {w}")
json.dump({k:v for k,v in changed.items()},open(f'{D}/changelog.json','w'),ensure_ascii=False,indent=1)
