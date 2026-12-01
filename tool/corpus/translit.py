# -*- coding: utf-8 -*-
"""Rough Devanagari -> latin transliteration, for FUZZY comparison only."""
import re, unicodedata

CONS = {
 'क':'k','ख':'kh','ग':'g','घ':'gh','ङ':'n',
 'च':'ch','छ':'chh','ज':'j','झ':'jh','ञ':'n',
 'ट':'t','ठ':'th','ड':'d','ढ':'dh','ण':'n',
 'त':'t','थ':'th','द':'d','ध':'dh','न':'n',
 'प':'p','फ':'ph','ब':'b','भ':'bh','म':'m',
 'य':'y','र':'r','ल':'l','व':'b','श':'s','ष':'s','स':'s','ह':'h',
 'ळ':'l','क़':'k','ख़':'kh','ग़':'g','ज़':'j','ड़':'d','ढ़':'dh','फ़':'f','य़':'y',
}
VOW = {'अ':'a','आ':'a','इ':'i','ई':'i','उ':'u','ऊ':'u','ऋ':'ri','ए':'e','ऐ':'ai','ओ':'o','औ':'au'}
MAT = {'ा':'a','ि':'i','ी':'i','ु':'u','ू':'u','ृ':'ri','े':'e','ै':'ai','ो':'o','ौ':'au','ॅ':'a','ॉ':'o'}
VIRAMA='्'; ANUSVARA='ं'; CHANDRA='ँ'; VISARGA='ः'; NUKTA='़'; AVAGRAHA='ऽ'

def translit(s):
    s = unicodedata.normalize('NFC', s)
    out=[]; i=0; n=len(s)
    while i<n:
        ch=s[i]
        if ch in CONS:
            out.append(CONS[ch]); i+=1
            # following marks
            if i<n and s[i]==NUKTA: i+=1
            if i<n and s[i]==VIRAMA:
                i+=1; continue           # no inherent vowel
            if i<n and s[i] in MAT:
                out.append(MAT[s[i]]); i+=1
            else:
                out.append('a')          # inherent
            while i<n and s[i] in (ANUSVARA,CHANDRA,VISARGA):
                out.append('n' if s[i]!=VISARGA else 'h'); i+=1
            continue
        if ch in VOW:
            out.append(VOW[ch]); i+=1
            while i<n and s[i] in (ANUSVARA,CHANDRA,VISARGA):
                out.append('n' if s[i]!=VISARGA else 'h'); i+=1
            continue
        if ch in ('०','१','२','३','४','५','६','७','८','९'):
            out.append(str(ord(ch)-0x0966)); i+=1; continue
        if ch in (AVAGRAHA,NUKTA,VIRAMA,ANUSVARA,CHANDRA,VISARGA,'‌','‍'):
            i+=1; continue
        out.append(ch); i+=1
    return ''.join(out)

ASP = [('chh','C'),('kh','K'),('gh','G'),('jh','J'),('th','T'),('dh','D'),
       ('ph','P'),('bh','B'),('ch','c'),('sh','s')]
def fuzz(s):
    """Latin -> consonant skeleton for fuzzy compare.
    Keeps aspiration, so bandhana != bandana."""
    s=s.lower()
    s=re.sub(r'[^a-z0-9]','',s)
    s=s.replace('q','k').replace('x','ks').replace('f','P')
    s=re.sub(r'(jny|gny|jn|ny|gy)','Y',s)
    for a,b in ASP: s=s.replace(a,b)
    s=s.replace('w','v').replace('b','v')
    s=s.replace('z','j')
    s=s.replace('ng','n')
    s=re.sub(r'([a-zA-Z])\1+', lambda m: m.group(1), s)
    s=s.replace('c','s')
    s=re.sub(r'h','',s)
    s=re.sub(r'[aeiou]','',s)
    return s

def syllables_deva(line):
    """Count aksharas (orthographic syllables) in a Devanagari line."""
    s=unicodedata.normalize('NFC',line); n=len(s); i=0; c=0
    while i<n:
        ch=s[i]
        if ch in CONS:
            i+=1
            if i<n and s[i]==NUKTA: i+=1
            while i<n and s[i]==VIRAMA:          # conjunct: skip cons after virama
                i+=1
                if i<n and (s[i] in CONS): 
                    i+=1
                    if i<n and s[i]==NUKTA: i+=1
                else: break
            else:
                if i<n and s[i] in MAT: i+=1
            c+=1
            while i<n and s[i] in (ANUSVARA,CHANDRA,VISARGA): i+=1
            continue
        if ch in VOW:
            c+=1; i+=1
            while i<n and s[i] in (ANUSVARA,CHANDRA,VISARGA): i+=1
            continue
        i+=1
    return c

def syllables_roman(line):
    """Approximate syllable count = vowel-group count."""
    s=line.lower()
    s=re.sub(r'[^a-z]',' ',s)
    return len(re.findall(r'[aeiou]+',s))
