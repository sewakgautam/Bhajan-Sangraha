# -*- coding: utf-8 -*-
"""Second pass: pull titles the index pages link to but no category holds.

The अनुक्रमणिका (index) pages are navigation tables listing stotras by deity.
Many of the pages they point at were never categorised, so a category walk
alone misses them.
"""
import json, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fetch_wikisource import api, fetch_content

LINK = re.compile(r"\[\[([^\]|#]+)")
SKIP_NS = ("वर्गः:", "फलकम्:", "Category:", "Template:", "File:", "Image:",
           "सञ्चिका:", "चित्रम्:", "Wikisource:", "Help:", "Talk:")


def main(out_dir):
    raw = json.load(open(os.path.join(out_dir, "raw_wikisource.json"),
                         encoding="utf-8"))
    have = set(raw)
    want = set()
    for title, src in raw.items():
        # Index pages are the ones built as wikitables of links.
        if "अनुक्रमणिका" not in src and not title.endswith("स्तोत्राणि"):
            continue
        for m in LINK.finditer(src):
            t = m.group(1).strip().rstrip(")").strip()
            if not t or t.startswith(SKIP_NS) or t in have:
                continue
            want.add(t)
    want = sorted(want)
    print(f"index pages reference {len(want)} titles not already fetched")
    if not want:
        return
    got = fetch_content(want)
    print(f"resolved {len(got)} of {len(want)}")
    raw.update(got)
    with open(os.path.join(out_dir, "raw_wikisource.json"), "w",
              encoding="utf-8") as f:
        json.dump(raw, f, ensure_ascii=False, indent=1)
    print(f"corpus now {len(raw)} pages")


if __name__ == "__main__":
    main(sys.argv[1])
