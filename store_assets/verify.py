#!/usr/bin/env python3
"""Normalise and check store_assets/final/, then write contact_sheet.png.

Rendering is supersampled where the art is reduced; this resamples it to the
exact Play size (Lanczos) and strips alpha. Exits non-zero on any violation.
"""
import os, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
FINAL = os.path.join(HERE, "final")
MB = 1024 * 1024
SPEC = {"phone": ((1080, 1920), 8 * MB, 8), "tablet7": ((1440, 2560), 8 * MB, 4),
        "tablet10": ((1980, 3520), 8 * MB, 4)}
bad, rows = [], []


def check(path, size, limit):
    im = Image.open(path)
    if im.size != size or im.mode != "RGB":
        im = im.convert("RGB")
        if im.size != size: im = im.resize(size, Image.LANCZOS)
        im.save(path, optimize=True)
    im = Image.open(path); im.load()
    n = os.path.getsize(path); rel = os.path.relpath(path, FINAL)
    if im.format != "PNG": bad.append(f"{rel}: {im.format}")
    if im.size != size: bad.append(f"{rel}: {im.size}")
    if im.mode != "RGB" or "transparency" in im.info: bad.append(f"{rel}: has alpha ({im.mode})")
    if n >= limit: bad.append(f"{rel}: {n / MB:.1f} MB")
    print(f"{rel:36} {im.width}x{im.height} {im.format} {im.mode} {n / 1024:7.0f} KB")
    return im


for lang in ("ne", "en"):
    for dev, (size, limit, least) in SPEC.items():
        d = os.path.join(FINAL, lang, dev)
        files = sorted(f for f in os.listdir(d) if f.endswith(".png"))
        if len(files) < least or len(files) > 8: bad.append(f"{lang}/{dev}: {len(files)} files")
        assert size[0] * 16 == size[1] * 9 and max(size) <= 3840
        rows.append([check(os.path.join(d, f), size, limit) for f in files])
    rows.append([check(os.path.join(FINAL, lang, "feature_graphic.png"), (1024, 500), 15 * MB),
                 check(os.path.join(FINAL, lang, "icon.png"), (512, 512), 1 * MB)])

H, G = 420, 16
thumbs = [[i.resize((round(i.width * H / i.height), H), Image.LANCZOS) for i in r] for r in rows]
W = max(sum(t.width + G for t in r) for r in thumbs) + G
sheet = Image.new("RGB", (W, len(rows) * (H + G) + G), "#e9e2da")
for y, r in enumerate(thumbs):
    x = G
    for t in r:
        sheet.paste(t, (x, G + y * (H + G))); x += t.width + G
sheet.save(os.path.join(HERE, "contact_sheet.png"), optimize=True)
print("\n".join(["FAIL"] + bad) if bad else "All checks passed")
sys.exit(bool(bad))
