// Verify a batch of new places against English Wikipedia and write <batch>.resolved.json.
// Usage: node tools/content/verify.mjs tools/content/batches/b01.txt [more files...]
// For every place: the source article (and coordinate article) must exist, every V: check string must occur in
// the article text, and lat/lon are taken from the coordinate article's primary Wikipedia coordinates.
import fs from 'node:fs';
import { parseBatch, article, norm, normNum, coordFromWikitext } from './lib.mjs';

const words = s => s.trim().split(/\s+/).filter(Boolean);
function lint(p) {
  const e = [];
  if (!p.clue || p.clue.length > 110) e.push(`clue length ${p.clue && p.clue.length}`);
  if (p.clue && !/[.?]$/.test(p.clue)) e.push('clue end');
  const c = (p.clue || '').toLowerCase();
  if (c.includes(p.answer.toLowerCase())) e.push('clue contains answer');
  for (const w of p.place.split(/[^\p{L}]+/u).filter(x => x.length > 3)) if (c.includes(w.toLowerCase())) e.push(`clue contains place word ${w}`);
  const body = (p.clue || '').slice(0, -1).replace(/\b(a\.m\.|p\.m\.|St\.|vs\.|Sr\.|Jr\.|Dr\.|Mt\.)/g, '');
  if (/[.!?]\s+[A-Z'"‘“]/.test(body) || /!/.test(p.clue || '')) e.push('clue not single sentence');
  const n = words(p.story || '').length;
  if (n < 40 || n > 70) e.push(`story ${n} words`);
  if (/[!—]/.test(p.story || '')) e.push('story ! or em dash');
  if (!/\d/.test(p.story || '')) e.push('story no number');
  if (!/\.$/.test(p.story || '')) e.push('story end');
  if (!p.storyTitle || p.storyTitle.length > 40) e.push('storyTitle length');
  if (!/^(\d{4})?$/.test(p.year)) e.push('year');
  if (!(p.radiusKm >= 10 && p.radiusKm <= 150)) e.push('radius');
  if (!(p.difficulty >= 1 && p.difficulty <= 5)) e.push('difficulty');
  return e;
}

let bad = 0;
for (const file of process.argv.slice(2)) {
  const ps = parseBatch(fs.readFileSync(file, 'utf8'), file);
  const out = [];
  for (const p of ps) {
    const probs = lint(p);
    const src = await article(p.src);
    const co = p.coord === p.src ? src : await article(p.coord);
    if (src.missing) probs.push(`source article missing: ${p.src}`);
    if (co.missing) probs.push(`coord article missing: ${p.coord}`);
    let lat = co.lat, lon = co.lon;
    if (lat == null && !src.missing && src.lat != null && p.coord === p.src) { lat = src.lat; lon = src.lon; }
    let coordHow = 'primary';
    if (lat == null && !co.missing) { const c = coordFromWikitext(co.text); if (c) { lat = c.lat; lon = c.lon; coordHow = 'infobox'; } }
    if (lat == null) probs.push(`no coordinates on ${p.coord}`);
    const hay = norm((src.text || '') + '\n' + (co.text || ''));
    const hayN = normNum(hay);
    const srcHay = hay;
    if (!srcHay.includes(norm(p.answer))) probs.push(`answer "${p.answer}" not mentioned in source article`);
    for (const c of p.checks) if (!hay.includes(norm(c)) && !hayN.includes(normNum(c))) probs.push(`check not found: "${c}"`);
    if (probs.length) { bad++; console.log(`✗ ${p.id}: ${probs.join(' | ')}`); }
    out.push({
      id: p.id, sport: p.sport, clue: p.clue, answer: p.answer, place: p.place, venue: p.venue, year: p.year,
      lat: lat == null ? null : Math.round(lat * 1e4) / 1e4, lon: lon == null ? null : Math.round(lon * 1e4) / 1e4,
      radiusKm: p.radiusKm, storyTitle: p.storyTitle, story: p.story, sourceName: 'Wikipedia', sourceURL: src.url || null,
      difficulty: p.difficulty, _ok: probs.length === 0, _problems: probs, _coordFrom: (co.title || p.coord) + ' (' + coordHow + ')',
    });
  }
  fs.writeFileSync(file.replace(/\.txt$/, '.resolved.json'), JSON.stringify(out, null, 1));
  console.log(`${file}: ${ps.length} places, ${out.filter(x => x._ok).length} ok`);
}
process.exitCode = bad ? 1 : 0;
