// Seeds the LOCAL Firestore emulator for integration_test/flows_test.dart.
const base = 'http://127.0.0.1:8080/v1/projects/bhajan-sangraha-pahadilabs/databases/(default)/documents';
const enc = (v) => v === null ? { nullValue: null }
  : typeof v === 'boolean' ? { booleanValue: v }
  : typeof v === 'number' ? { integerValue: String(v) }
  : v instanceof Date ? { timestampValue: v.toISOString() }
  : Array.isArray(v) ? { arrayValue: { values: v.map(enc) } }
  : { stringValue: v };
const put = async (path, data) => {
  const fields = Object.fromEntries(Object.entries(data).map(([k, v]) => [k, enc(v)]));
  const r = await fetch(`${base}/${path}`, {
    method: 'PATCH', headers: { Authorization: 'Bearer owner', 'Content-Type': 'application/json' },
    body: JSON.stringify({ fields }) });
  if (!r.ok) throw new Error(`${path}: ${await r.text()}`);
};
const day = 86400000, now = Date.now();
const text = (n) => ({ number: n, title_devanagari: `भजन ${n}`, title_roman: `Bhajan ${n}`, lyrics_devanagari: 'राम', lyrics_roman: 'Ram',
  category: 'ram', keywords: [], first_line_devanagari: 'राम', first_line_roman: 'Ram', is_published: true, updated_at: new Date(now - n * day) });
for (const n of [1, 2, 3]) await put(`bhajans/b${n}`, text(n));
await put('bhajans/bad', { is_published: true, number: 9, updated_at: new Date(now) }); // no title, no lyrics
await put('bhajans/draft', { ...text(8), is_published: false });
for (const n of [1, 2]) await put(`shloks/s${n}`, { ...text(n), deity: 'ram' });
await put('mantras/gayatri', { order: 1, deity: 'surya', deity_devanagari: 'सूर्य', title_devanagari: 'गायत्री मन्त्र', title_roman: 'Gayatri Mantra', text_devanagari: 'ॐ भूर्भुवः स्वः', text_roman: 'Om bhur bhuvah svah', is_active: true, updated_at: new Date(now) });
await put('pujas/ganesh', { order: 1, name_devanagari: 'श्री गणेश पूजा', subtitle_devanagari: 'विघ्न निवारण', icon: 'ganesh', content_json: '{}', is_active: true, updated_at: new Date(now) });
for (const v of [46, 47, 48]) await put(`gita_quotes/g2_${v}`, { number: v, chapter: 2, verse: v, chapter_verse: `अध्याय २ - श्लोक ${v}`, text_devanagari: `श्लोक पाठ ${v}`, speaker: 'krishna', is_active: true, updated_at: new Date(now) });
await put('categories/ram', { name_devanagari: 'राम', name_english: 'Ram', sort_order: 1 });
await put('mandalis/TEST', { name: 'Test Mandali', createdBy: 'gopal', admins: ['gopal'], mode: 'line', memberCount: 2 });
await put('mandalis/TEST/members/gopal', { name: 'Gopal', role: 'admin', position: 1 });
await put('mandalis/TEST/members/sita', { name: 'Sita', role: 'member', position: 2 });
for (let i = 1; i <= 25; i++) await put(`mandalis/TEST/sessions/past${i}`, { scheduledAt: new Date(now - i * 7 * day), venueLabel: 'Old', status: 'upcoming', isMandir: false, durationMinutes: 120 });
await put('mandalis/TEST/sessions/next', { scheduledAt: new Date(now + 2 * day), venueLabel: 'Sita ko ghar', hostUid: 'sita', status: 'upcoming', isMandir: false, durationMinutes: 120 });
console.log('seeded');
