// Prints distribution and reuse figures for docs/content-notes.md: node tools/content/report.mjs
import fs from 'node:fs';
import path from 'node:path';
import { here, contentFile, km } from './lib.mjs';
const vsrc = fs.readFileSync(path.join(here, '..', 'validate-content.mjs'), 'utf8');
const CONTINENT = eval('(' + vsrc.match(/const CONTINENT = (\{[\s\S]*?\n\});/)[1] + ')');
const c = JSON.parse(fs.readFileSync(contentFile, 'utf8'));
const legacy = JSON.parse(fs.readFileSync(path.join(here, 'legacy-content.json'), 'utf8'));
const byId = new Map(c.places.map(p => [p.id, p]));
const cont = p => CONTINENT[p.place.split(',').pop().trim()];
const same = JSON.stringify(c.days.slice(0, 16)) === JSON.stringify(legacy.days)
  && legacy.places.every(p => JSON.stringify(p) === JSON.stringify(byId.get(p.id)))
  && JSON.stringify(c.packs) === JSON.stringify(legacy.packs);
console.log('launch content unchanged:', same);
const tally = (ps, f) => Object.entries(ps.reduce((m, p) => (m[f(p)] = (m[f(p)] || 0) + 1, m), {})).sort((a, b) => b[1] - a[1]);
const dayOf = new Map(); c.days.forEach((d, i) => d.forEach(id => dayOf.set(id, i + 1)));
const daily = c.days.flat().map(id => byId.get(id));
const newDaily = daily.filter(p => dayOf.get(p.id) > 16);
const specialIds = new Set(c.specials.flatMap(s => s.placeIds));
console.log('places', c.places.length, 'daily', daily.length, 'new daily', newDaily.length, 'special places', specialIds.size);
for (const [label, ps] of [['all 90 days', daily], ['days 17-90', newDaily]]) {
  console.log(`\n${label} continents:`, tally(ps, cont).map(([k, v]) => `${k} ${v} (${Math.round(100 * v / ps.length)}%)`).join(', '));
  console.log(`${label} sports:`, tally(ps, p => p.sport).map(([k, v]) => `${k} ${v}`).join(', '));
}
const perDay = c.days.map(d => new Set(d.map(id => cont(byId.get(id)))).size);
console.log('\ncontinents per day: min', Math.min(...perDay), 'avg', (perDay.reduce((a, b) => a + b) / perDay.length).toFixed(2));
console.log('sports per day all 5 distinct:', c.days.every(d => new Set(d.map(id => byId.get(id).sport)).size === 5));
// reuse clusters
const seen = new Set();
console.log('\nreused locations (daily answers within 25 km):');
for (const p of daily) {
  if (seen.has(p.id)) continue;
  const grp = daily.filter(q => km(p, q) < 25);
  if (grp.length < 2) continue;
  grp.forEach(q => seen.add(q.id));
  console.log(`- ${grp.map(q => `${q.answer} (${q.id}, day ${dayOf.get(q.id)})`).join('; ')}`);
}
