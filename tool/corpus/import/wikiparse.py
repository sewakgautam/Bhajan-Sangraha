# -*- coding: utf-8 -*-
"""Turn Wikisource wikitext into clean Devanagari verse lines.

Conservative by design: anything this cannot confidently reduce to plain
verse is dropped rather than guessed at, because a corrupted devotional
text is worse than a missing one.
"""
import re

DEVA = re.compile(r"[ऀ-ॿ]")


def _match_braces(src, start):
    """End index of the {{...}} that starts at `start`, brace-matched.

    A regex cannot do this. Headers routinely nest -- `| title = {{PAGENAME}}`
    -- and a non-greedy `\{\{.*?\}\}` stops at the inner close, leaving the
    rest of the header to be mistaken for verse. That is how
    `| author = ...` ended up in the lyrics of 15 entries.
    """
    depth, i, n = 0, start, len(src)
    while i < n - 1:
        two = src[i:i + 2]
        if two == "{{":
            depth += 1
            i += 2
            continue
        if two == "}}":
            depth -= 1
            i += 2
            if depth == 0:
                return i
            continue
        i += 1
    return -1


def _header_span(src):
    """(start, end) of the header template, or None."""
    m = re.search(r"\{\{\s*header\b", src, re.I)
    if not m:
        return None
    end = _match_braces(src, m.start())
    return (m.start(), end) if end > 0 else None


def header_fields(src):
    """Fields from the {{header|...}} block, if present."""
    span = _header_span(src)
    if not span:
        return {}
    inner = src[span[0] + 2:span[1] - 2]
    # Drop nested templates before splitting on | so their pipes do not
    # fragment the field list.
    for _ in range(6):
        new = re.sub(r"\{\{[^{}]*\}\}", "", inner)
        if new == inner:
            break
        inner = new
    inner = re.sub(r"\[\[[^\]]*\]?\]?", "", inner)
    out = {}
    for part in inner.split("|"):
        if "=" in part:
            k, v = part.split("=", 1)
            out[k.strip().lower()] = v.strip()
    return out


def strip_markup(src):
    # Drop whole blocks first.
    span = _header_span(src)
    if span:
        src = src[:span[0]] + src[span[1]:]
    src = re.sub(r"<!--.*?-->", "", src, flags=re.S)
    src = re.sub(r"<ref[^>]*?/>", "", src)
    src = re.sub(r"<ref.*?</ref>", "", src, flags=re.S | re.I)
    # Only these carry no verse. NOT <div>/<pre>: Wikisource wraps poems in
    # <div class="verse"><pre>, and deleting those blocks wholesale silently
    # emptied pages like गोविन्दाष्टकम् -- the tags go, the contents stay.
    src = re.sub(r"<(table|gallery|score|timeline|ref)\b.*?</\1>", "", src,
                 flags=re.S | re.I)
    src = re.sub(r"\{\|.*?\|\}", "", src, flags=re.S)          # wiki tables
    # Trailing ]] is sometimes missing on these pages, so tolerate 0-2.
    src = re.sub(r"\[\[\s*(वर्गः|Category|श्रेणी)\s*:[^\]\n]*\]{0,2}", "",
                 src, flags=re.I)
    src = re.sub(r"\[\[\s*(File|Image|चित्रम्|सञ्चिका)\s*:.*?\]\]", "", src, flags=re.I)
    # Remaining templates, innermost first.
    for _ in range(6):
        new = re.sub(r"\{\{[^{}]*\}\}", "", src)
        if new == src:
            break
        src = new
    # Links: keep the display text.
    src = re.sub(r"\[\[[^\]|]*\|([^\]]*)\]\]", r"\1", src)
    src = re.sub(r"\[\[([^\]]*)\]\]", r"\1", src)
    src = re.sub(r"\[(?:https?|//)\S+\s+([^\]]*)\]", r"\1", src)
    src = re.sub(r"\[(?:https?|//)\S+\]", "", src)
    src = re.sub(r"<[^>]+>", "", src)                           # any other html
    src = re.sub(r"'{2,}", "", src)                             # bold/italic
    src = re.sub(r"^[=]{1,6}\s*(.*?)\s*[=]{1,6}\s*$", r"\1", src, flags=re.M)
    src = re.sub(r"^[*#:;]+\s*", "", src, flags=re.M)           # list markers
    src = re.sub(r"^-{4,}\s*$", "", src, flags=re.M)
    src = src.replace("&nbsp;", " ").replace("&amp;", "&")
    # Zero-width joiners litter these pages and break rendering downstream.
    src = re.sub(r"[​‌‍﻿]", "", src)
    return src


def verse_lines(src):
    """Clean, Devanagari-bearing lines, blank runs collapsed."""
    out = []
    for raw in strip_markup(src).split("\n"):
        ln = re.sub(r"[ \t ]+", " ", raw).strip()
        if not ln:
            if out and out[-1] != "":
                out.append("")
            continue
        if not DEVA.search(ln):     # stray latin/navigation residue
            continue
        out.append(ln)
    while out and out[-1] == "":
        out.pop()
    while out and out[0] == "":
        out.pop(0)
    return out
