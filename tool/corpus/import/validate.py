# -*- coding: utf-8 -*-
"""Final structural check on the candidate sets before anyone uploads them.

Deliberately NOT a Devanagari-vs-Roman consistency check: for the Sanskrit
set the Roman is derived from the Devanagari, so comparing them would only
confirm that the romanizer is self-consistent. What is worth checking is
that nothing is empty, nothing carries markup, and nothing collides.
"""
import json, os, re, sys

DEVA = re.compile(r'[ऀ-ॿ]')
LATIN_IN_DEVA = re.compile(r'[ऀ-ॿ][A-Za-z]|[A-Za-z][ऀ-ॿ]')
MARKUP = re.compile(r'\{\{|\}\}|\[\[|\]\]|</?[a-z][^>]*>|^\s*\|',
                    re.M | re.I)
HEADER_FIELD = re.compile(
    r'\b(author|title|translator|section|previous|next|notes|year)\s*=', re.I)

REQUIRED = ['title_devanagari', 'title_roman', 'lyrics_devanagari',
            'category', 'first_line_devanagari', 'source_url',
            'source_license']


def check(path, expect_roman):
    rows = json.load(open(path, encoding='utf-8'))
    problems = []

    def bad(r, msg):
        problems.append(f'{r.get("title_devanagari", "?")[:40]}: {msg}')

    seen_title, seen_body = {}, {}
    for r in rows:
        for k in REQUIRED:
            if not (r.get(k) or '').strip():
                bad(r, f'empty {k}')
        if not DEVA.search(r.get('lyrics_devanagari', '')):
            bad(r, 'no Devanagari in lyrics')
        if expect_roman and not (r.get('lyrics_roman') or '').strip():
            bad(r, 'empty lyrics_roman')
        if LATIN_IN_DEVA.search(r.get('lyrics_devanagari', '')):
            bad(r, 'Latin glued to Devanagari')
        for field in ('lyrics_devanagari', 'title_devanagari'):
            v = r.get(field) or ''
            if MARKUP.search(v) and field == 'title_devanagari':
                bad(r, f'markup in {field}')
            if HEADER_FIELD.search(v):
                bad(r, f'header field leaked into {field}')
        if not str(r.get('source_url', '')).startswith('https://'):
            bad(r, 'source_url not https')
        if r.get('n_lines', 0) < 4:
            bad(r, f'only {r.get("n_lines")} lines')

        t = re.sub(r'\s+', '', r.get('title_devanagari', ''))
        if t in seen_title:
            bad(r, 'duplicate title')
        seen_title[t] = 1
        b = re.sub(r'\s+', '', r.get('lyrics_devanagari', ''))[:400]
        if b and b in seen_body:
            bad(r, f'duplicate body (same as {seen_body[b][:30]})')
        seen_body[b] = r.get('title_devanagari', '?')

    name = os.path.basename(path)
    print(f'{name}: {len(rows)} records, {len(problems)} problems')
    for p in problems[:30]:
        print(f'    - {p}')
    if len(problems) > 30:
        print(f'    ... and {len(problems) - 30} more')
    return len(problems)


if __name__ == '__main__':
    d = sys.argv[1]
    n = check(os.path.join(d, 'candidates.json'), expect_roman=True)
    n += check(os.path.join(d, 'candidates_nepali.json'), expect_roman=False)
    print('\nOK' if n == 0 else f'\n{n} problems to resolve')
    raise SystemExit(1 if n else 0)
