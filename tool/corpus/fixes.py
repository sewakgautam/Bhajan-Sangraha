# -*- coding: utf-8 -*-
"""Curated fix table for the Bhajan Sangraha corpus.

PRINCIPLE: only change a form that is simply WRONG. Never merge two forms that
are grammatically distinct in Nepali, even when they look like 'variants' --
doing so would corrupt the grammar, which is worse than inconsistent spelling.
"""

# ---------------------------------------------------------------- DEVANAGARI
# Vowel-length / nasal misspellings where one form is plainly non-standard.
# key = wrong form, value = standard form. Whole-word matches only.
DEVA_WORD = {
    # --- plain vowel-length errors -------------------------------------
    'तिमि':'तिमी', 'हामि':'हामी', 'हरी':'हरि', 'फुल':'फूल', 'मलाइ':'मलाई',
    'रुप':'रूप', 'सिता':'सीता', 'भक्ती':'भक्ति', 'मुक्ती':'मुक्ति',
    'ज्योती':'ज्योति', 'आरति':'आरती', 'डमरू':'डमरु', 'डम्बरु':'डमरु', 'माथी':'माथि',
    'शिरमाथी':'शिरमाथि', 'शीरमा':'शिरमा', 'मिठो':'मीठो', 'पुजा':'पूजा',
    'गोपीनी':'गोपिनी', 'डाडा':'डाँडा', 'देऊ':'देउ', 'देऊन':'देउन',
    'नन्दि':'नन्दी', 'ताँती':'ताँति', 'कुबुद्धी':'कुबुद्धि', 'शक्ती':'शक्ति',
    'बुद्धी':'बुद्धि', 'धेरौ':'धेरै', 'पाहाडको':'पहाडको', 'दिप':'दीप',
    'धुप':'धूप', 'दिब्य':'दिव्य', 'पुर्निमाको':'पूर्णिमाको', 'कोटी':'कोटि',
    'जानू':'जानु', 'मायाँ':'माया', 'सागार':'सागर', 'रुपी':'रूपी',
    'ठुलो':'ठूलो', 'चङी':'चङ्गी', 'पक्षा':'पक्ष', 'निलकण्ठ':'नीलकण्ठ',
    'त्रिशुल':'त्रिशूल', 'सम्झान्छु':'सम्झन्छु', 'घाँटिभरी':'घाँटीभरि',
    # --- outright typos (letter wrong / transposed) --------------------
    'गगां':'गंगा',          # transposed
    'आखाँ':'आँखा',          # chandrabindu on the wrong letter
    'नाारद':'नारद',         # doubled aa-matra
    'मकालि':'महाकाली',      # dropped syllable
    'घर्ति':'धरती',         # घ for ध
    'वन्दावन':'वृन्दावन',   # dropped ृ
    'दारी':'दाढी',          # र for ढ  (beard)
    'कॉपे':'काँपे',         # candra-O instead of chandrabindu
    'संझना':'सम्झना',
    'औंशी':'औँसी',
    'ढुलल':'ढुल्ल',
    'विश्वभर':'विश्वम्भर',
    'ब्रम्ह':'ब्रह्म', 'ब्रम्हा':'ब्रह्मा', 'ब्रम्हादी':'ब्रह्मादि',
    'कृमी':'कृमि',
    # --- wrong word-final halanta (these nouns take no halanta) --------
    'भाङको':'भाङ्को', 'भाङकै':'भाङ्कै', 'भाङके':'भाङ्के', 'भाङ':'भाङ',
    'घडी':'घडी',
    'नाम्':'नाम', 'रुप्':'रूप', 'छैन्':'छैन', 'सन्तान्':'सन्तान', 'चुप्':'चुप',
}

# Grammatically DISTINCT pairs that look like variants -- DO NOT TOUCH.
# Recorded so the report can explain why they were left alone.
DO_NOT_MERGE = {
    'कि/की':      'कि = "that/or"; की = genitive-fem / question particle',
    'जाउँ/जाउ':   'जाउँ = 1st person; जाउ = imperative',
    'गए/गएँ':     'गए = 3rd plural; गएँ = 1st singular',
    'भए/भएँ':     'भए = 3rd plural; भएँ = 1st singular',
    'छौ/छौं':     'छौ = 2nd person; छौं = 1st plural',
    'गर्छौ/गर्छौं':'गर्छौ = 2nd person; गर्छौं = 1st plural',
    'गरे/गरें':   'गरे = 3rd plural; गरें = 1st singular',
    'पाउ/पाउँ':   'पाउ = imperative; पाउँ = 1st singular',
    'चढाउ/चढाउँ': 'imperative vs 1st singular',
    'गरि/गरी':    'गरि- is a bound prefix form; गरी is the participle',
    'बलि/बली':    'बलि = offering/Bali; बली = strong',
    'नि/नी':      'both are live Nepali particles',
    'भरि/भरी':    'भरि = "full of"; भरी = "filled"',
    'पारि/पारी':  'पारि = "across"; पारी = "having made"',
    'आउनु/आउने':  'infinitive vs participle',
    'जानु/जाने':  'infinitive vs participle',
    'विष्णु/विष्णुं':'विष्णुं is correct Sanskrit accusative inside the shloka',
    'भगवान/भगवान्':'भगवान् is the correct Sanskrit stem; both are defensible',
    'होस/होस्':   'होस् is the correct Nepali optative',
    'जान्छन/जान्छन्':'जान्छन् is the correct 3rd-plural form',
    'हुन्छन्/गर्दछन्/बस्छन्':'word-final halanta is CORRECT for 3rd-plural verbs',
    'सँधै/सधैं/सधै/सधैँ':'all four attested; सधैँ preferred but not a clear error',
}

# ---------------------------------------------------------------- ROMAN
# Non-ASCII -> ASCII (unsearchable / untypeable on a phone keyboard),
# plus clear romanization typos.
ROMAN_WORD = {
    'jñaanako':'gyaanako', 'jñaana':'gyaana', 'ajñaanalaai':'agyaanalaai',
    'Ajñaanalaai':'Agyaanalaai', 'Jñaanako':'Gyaanako',
    'dhaaraṇa':'dhaarana',
    'choro':'chhoro', 'Choro':'Chhoro',
    'Jancha':'Janchha',
    'baachha':'baachchha', 'baachhako':'baachchhako', 'Baachhale':'Baachchhale',
    'rachaundchhin':'rachaunchhin',
    'nahodhuna':'nachhodna',
    'sapala':'saphala',
    'dulala':'dhulla',
    'suhaako':'suhaeko',
    'Aatmano':'Aatmako',
    'discoma':'diskoma',
    'gaaundhai':'gaaundai',
    'lyaundachhan':'lyaaunchhan',
    'Keseereenandana':'Kesareenandana',
    'Teaja':'Teja',
    'Subeesa':'Subesa',
    'Keesa':'Kesa',
    'Kubeera':'Kubera',
    'Tumaaree':'Tumhaaree',
    'Dulaaree':'Dulaare',
    'Cheeraa':'Chera',
    'kribhi':'krimi',
    'pangti':'pankti',
    'chhadaula':'chadhaula',
    'Saamhapakha':'Saanjhapakha',
    'Ghari':'Ghadi',
    'padhi':'pachhi',
    'liin':'liin',
}

# Headings mislabelled in the Roman column of #66
ROMAN_LINE = {
    'Ganesha Dhyaana Mantra':'Ganesha Dhyaana Shloka',
    'Vishnu Dhyaana Mantra':'Vishnu Dhyaana Shloka',
}

# Bhajans whose Roman text lost its line breaks (rhythm destroyed)
REFLOW = ['bhajan-053','bhajan-054','bhajan-055','bhajan-056',
          'bhajan-057','bhajan-058','bhajan-059','bhajan-060']

BAD_YOUTUBE = {'bhajan-017':('https://music.youtube.com/watch?v=VoJRyIoSKug',
                             'https://www.youtube.com/watch?v=VoJRyIoSKug')}
