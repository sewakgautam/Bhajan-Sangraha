# -*- coding: utf-8 -*-
"""Third pass: pages whose text is transcluded from a proofread scan.

Many of the best entries are not verse in their own wikitext at all -- they
are a single ProofreadPage call:

    <pages index="बृहत्स्तोत्ररत्नाकरः (प्रथमः भागः).pdf" from="446" to="447" />

The verse itself lives in the Page: namespace, where volunteers typed and
proofread it against the scanned book. That is the highest-quality tier in
the whole corpus, and it is the only one that yields a real book name AND a
printed page number, which is what source_book / source_page want.

So these are fetched rendered (action=parse) rather than raw.
"""
import html as htmlmod
import json, os, re, sys, time, urllib.error, urllib.parse, urllib.request
from html.parser import HTMLParser

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fetch_wikisource import API, UA, _throttle
from wikiparse import verse_lines

DEVA = re.compile(r"[ऀ-ॿ]")


def parse_page(title):
    """Rendered HTML for one page."""
    body = urllib.parse.urlencode(dict(
        action="parse", page=title, prop="text", formatversion="2",
        format="json", maxlag="5", disablelimitreport="1")).encode()
    for attempt in range(8):
        _throttle()
        req = urllib.request.Request(API, data=body,
                                     headers={"User-Agent": UA})
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                d = json.loads(r.read().decode("utf-8"))
        except urllib.error.HTTPError as e:
            delay = 4 * (2 ** attempt)
            ra = e.headers.get("Retry-After") if e.headers else None
            if ra and ra.isdigit():
                delay = max(int(ra), 1)
            print(f"    ! HTTP {e.code}, waiting {delay}s", file=sys.stderr)
            time.sleep(delay)
            continue
        except Exception as e:
            print(f"    ! {type(e).__name__}: {e}", file=sys.stderr)
            time.sleep(3 * (attempt + 1))
            continue
        if "error" in d:
            if d["error"].get("code") == "maxlag":
                time.sleep(5 * (attempt + 1))
                continue
            return None
        return d.get("parse", {}).get("text")
    return None


class PoemExtractor(HTMLParser):
    """Pull verse text out of the prp-pages-output / poem divs.

    Tracks nesting by depth so a </div> inside the output does not end
    collection early, and records pagenum markers for source_page.
    """

    DROP = {"table", "style", "script", "sup", "noscript"}

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.out = []
        self.pages = []
        self._depth = 0          # div nesting inside the output region
        self._on = False
        self._drop = 0
        self._centered = 0

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        cls = a.get("class", "") or ""
        if tag in self.DROP:
            self._drop += 1
            return
        if tag == "span" and "pagenum" in cls:
            # title="पृष्ठम्:<book>.pdf/<page>" -- the printed page number.
            t = a.get("title", "")
            if "/" in t:
                self.pages.append(t.rsplit("/", 1)[1])
        if tag == "div":
            if not self._on and ("prp-pages-output" in cls or "poem" in cls):
                self._on = True
                self._depth = 1
                return
            if self._on:
                self._depth += 1
                # Centred blocks are the ॥ title ॥ / ॥ इति ॥ frames.
                if "tiInherit" in cls or "text-align:center" in (
                        a.get("style", "") or ""):
                    self._centered += 1
        elif tag in ("br", "p") and self._on:
            self.out.append("\n")

    def handle_endtag(self, tag):
        if tag in self.DROP:
            self._drop = max(0, self._drop - 1)
            return
        if tag == "p" and self._on:
            self.out.append("\n")
        if tag == "div" and self._on:
            self._depth -= 1
            if self._centered:
                self._centered -= 1
            if self._depth <= 0:
                self._on = False

    def handle_data(self, d):
        if self._on and not self._drop:
            self.out.append(d)

    def text(self):
        return htmlmod.unescape("".join(self.out))


def extract(html):
    p = PoemExtractor()
    p.feed(html)
    lines, blank = [], False
    for raw in p.text().split("\n"):
        ln = re.sub(r"[ \t ​‌‍]+", " ", raw).strip()
        if not ln:
            blank = True
            continue
        if not DEVA.search(ln):
            continue
        if blank and lines:
            lines.append("")
        blank = False
        lines.append(ln)
    while lines and lines[-1] == "":
        lines.pop()
    return lines, p.pages


def main(out_dir):
    path = os.path.join(out_dir, "raw_wikisource.json")
    raw = json.load(open(path, encoding="utf-8"))

    todo = []
    for title, src in raw.items():
        if "<pages" not in src:
            continue
        if len([x for x in verse_lines(src) if x]) >= 4:
            continue            # wikitext already gave us the verse
        todo.append(title)
    print(f"{len(todo)} transcluded pages to render")

    got = {}
    for i, t in enumerate(todo, 1):
        html = parse_page(t)
        if not html:
            continue
        lines, pages = extract(html)
        if len([x for x in lines if x]) < 2:
            continue
        m = re.search(r'<pages\s+index="([^"]+)"', raw[t])
        got[t] = {
            "lines": lines,
            "scan_index": m.group(1) if m else None,
            "scan_pages": pages,
        }
        if i % 20 == 0 or i == len(todo):
            print(f"    rendered {i}/{len(todo)}, kept {len(got)}", flush=True)

    dest = os.path.join(out_dir, "proofread.json")
    with open(dest, "w", encoding="utf-8") as f:
        json.dump(got, f, ensure_ascii=False, indent=1)
    print(f"\nwrote {len(got)} proofread texts -> {dest}")


if __name__ == "__main__":
    main(sys.argv[1])
