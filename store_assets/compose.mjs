// Composes store_assets/final/ from store_assets/raw/ with headless Chromium,
// whose HarfBuzz shaping gets Devanagari conjuncts and matras right.
import { chromium } from 'playwright';
import { readFileSync, writeFileSync, mkdirSync, rmSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const captions = JSON.parse(readFileSync(join(here, 'captions.json')));
const shots = Object.keys(captions.ne).filter((k) => k !== 'feature');

// Tablets are placed at exactly 1:1 so their pixels are untouched. The phone
// is reduced, so it renders at 2x and verify.py resamples it down (Lanczos).
const layouts = {
  phone:    { w: 1080, h: 1920, scale: 2, cap: [70, 300],  font: { ne: 104, en: 98 },  dev: 856,  top: 420, bezel: 16, r: 74 },
  tablet7:  { w: 1440, h: 2560, scale: 1, cap: [70, 380],  font: { ne: 134, en: 126 }, dev: 1200, top: 520, bezel: 24, r: 52 },
  tablet10: { w: 1980, h: 3520, scale: 1, cap: [110, 540], font: { ne: 190, en: 178 }, dev: 1600, top: 760, bezel: 30, r: 64 },
};

// The home screen's own ornament: see _MandalaPainter in
// lib/widgets/mandala_backdrop.dart. Same rings, same 18 petals.
function mandala(size, style, opacity, width = 1.5) {
  const R = size / 2, n = 18;
  const at = (r, a) => `${(R + r * Math.cos(a)).toFixed(2)} ${(R + r * Math.sin(a)).toFixed(2)}`;
  let d = '';
  const ring = (i, o, k) => {
    for (let j = 0; j < k; j++) {
      const a = (2 * Math.PI / k) * j, s = Math.PI / k;
      d += `M${at(i * R, a)}Q${at(o * R, a - s)} ${at(o * R, a)}Q${at(o * R, a + s)} ${at(i * R, a)}`;
    }
  };
  ring(0.52, 0.78, n); ring(0.78, 0.98, n * 2);
  const c = [0.3, 0.52, 0.78].map((r) => `<circle cx="${R}" cy="${R}" r="${R * r}"/>`).join('');
  return `<svg class="mandala" width="${size}" height="${size}" style="${style};opacity:${opacity};stroke-width:${width}">${c}<path d="${d}"/></svg>`;
}
const css = pathToFileURL(join(here, 'template/style.css')).href;
const page$ = (lang, body) => `<!doctype html><html lang="${lang}"><meta charset="utf-8"><link rel="stylesheet" href="${css}"><body>${body}</body></html>`;
const raw = (dev, shot) => pathToFileURL(join(here, 'raw', dev, `${shot}.png`)).href;

const browser = await chromium.launch();
const tmp = join(here, '.page.html');
async function render(html, { w, h, scale = 1 }, out) {
  const page = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: scale });
  writeFileSync(tmp, html);
  await page.goto(pathToFileURL(tmp).href);
  const problems = await page.evaluate(async () => {
    await document.fonts.ready;
    await Promise.all([...document.images].map((i) => i.decode()));
    const bad = [];
    if (![...document.fonts].some((f) => f.status === 'loaded')) bad.push('font not loaded');
    for (const el of document.querySelectorAll('[data-fit]')) {
      const box = document.createRange(); box.selectNodeContents(el);
      const r = box.getBoundingClientRect(), m = innerWidth * 0.04;
      if (r.left < m || r.right > innerWidth - m || r.top < 0 || r.bottom > innerHeight) bad.push('text overflow: ' + el.textContent);
      const brs = el.querySelectorAll('br').length + 1, lh = parseFloat(getComputedStyle(el).lineHeight);
      if (r.height > lh * brs * 1.2) bad.push('unexpected wrap: ' + el.textContent);
    }
    return bad;
  });
  if (problems.length) throw new Error(`${out}: ${problems.join('; ')}`);
  mkdirSync(dirname(out), { recursive: true });
  await page.screenshot({ path: out });
  await page.close();
}

rmSync(join(here, 'final'), { recursive: true, force: true });
for (const lang of ['ne', 'en']) {
  const out = join(here, 'final', lang);
  for (const [dev, L] of Object.entries(layouts)) {
    for (const shot of shots) {
      const m = Math.round(L.w * 1.25);
      const outer = L.dev + 2 * L.bezel;
      await render(page$(lang, `
        ${mandala(m, `left:${(L.w - m) / 2}px;top:${Math.round(L.top * 0.52 - m / 2)}px`, 0.2, L.w / 600)}
        <h1 data-fit style="top:${L.cap[0]}px;height:${L.cap[1]}px;font-size:${L.font[lang]}px"><span>${captions[lang][shot]}</span></h1>
        <div class="device" style="left:${(L.w - outer) / 2}px;top:${L.top - L.bezel}px;width:${outer}px;padding:${L.bezel}px;border-radius:${L.r + L.bezel}px">
          <img src="${raw(dev, shot)}" style="border-radius:${L.r}px"></div>`), L, join(out, dev, `${shot}.png`));
    }
  }
  const f = captions[lang].feature;
  await render(page$(lang, `
    ${mandala(760, 'left:-90px;top:-130px', 0.22)}
    <div data-fit style="position:absolute;left:96px;top:${lang === 'ne' ? 138 : 158}px;width:500px">
      <div style="font-weight:800;font-size:${lang === 'ne' ? 104 : 62}px;line-height:1.3;white-space:nowrap">${f.title}</div>
      <div style="font-weight:500;font-size:${lang === 'ne' ? 37 : 31}px;line-height:1.5;color:var(--light);white-space:nowrap">${f.line}</div></div>
    <div class="device" style="left:616px;top:42px;width:304px;padding:7px;border-radius:38px">
      <img src="${raw('phone', '03_list')}" style="border-radius:31px"></div>`),
    { w: 1024, h: 500, scale: 2 }, join(out, 'feature_graphic.png'));
  await render(page$(lang, `
    <div style="position:absolute;inset:0;background:radial-gradient(75% 75% at 50% 46%, #7a2030, #350712)"></div>
    <div class="om" style="font-weight:800;font-size:400px;line-height:1;color:var(--light)"><span id="om">ॐ</span></div>
    <script>
      // Centre on the ink, not the line box: the glyph sits high in its em.
      document.fonts.load('800 400px Mukta', 'ॐ').then(() => {
        const c = document.createElement('canvas').getContext('2d'); c.font = '800 400px Mukta';
        const m = c.measureText('ॐ'), el = document.getElementById('om');
        const w = m.actualBoundingBoxLeft + m.actualBoundingBoxRight, h = m.actualBoundingBoxAscent + m.actualBoundingBoxDescent;
        const k = 310 / Math.max(w, h);
        document.querySelector('.om').innerHTML = '<svg width="512" height="512" viewBox="0 0 512 512"><text font-family="Mukta" font-weight="800" fill="#FFA85C" font-size="' + 400 * k + '" x="' + (256 - (m.actualBoundingBoxRight - m.actualBoundingBoxLeft) * k / 2) + '" y="' + (256 + (m.actualBoundingBoxAscent - m.actualBoundingBoxDescent) * k / 2) + '">ॐ</text></svg>';
      });
    </script>`),
    { w: 512, h: 512, scale: 2 }, join(out, 'icon.png'));
}

rmSync(tmp);
await browser.close();
