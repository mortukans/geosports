// Build app/GeoSports/Resources/content.json from:
//   tools/content/legacy-content.json      the launch content (days 1-16, 3 specials, 2 packs), kept exactly
//   tools/content/batches/b*.resolved.json new daily places (verified by verify.mjs)
//   tools/content/batches/s*.resolved.json new special places
//   tools/content/specials.json            the new specials (placeIds refer to s* places)
// The new days 17..DAYS are scheduled automatically (deterministic seed) under the validator's rules.
// Usage: node tools/content/build.mjs [--seed N] [--dry]
import fs from 'node:fs';
import path from 'node:path';
import { here, contentFile, km } from './lib.mjs';

const DAYS = 90, SIZE = 5, LEGACY_DAYS = 16;
const SLOT = [[1, 2], [3], [3], [4, 5], [2]];
const REUSE_KM = 25, MAX_REUSE = 3, MIN_GAP = 21;
const args = process.argv.slice(2);
const seedArg = args.includes('--seed') ? Number(args[args.indexOf('--seed') + 1]) : 1;
const dry = args.includes('--dry');

// continent table is read from the validator so there is a single source of truth
const vsrc = fs.readFileSync(path.join(here, '..', 'validate-content.mjs'), 'utf8');
const CONTINENT = eval('(' + vsrc.match(/const CONTINENT = (\{[\s\S]*?\n\});/)[1] + ')');
const country = p => p.place.split(',').pop().trim();
const cont = p => CONTINENT[country(p)];

const legacy = JSON.parse(fs.readFileSync(path.join(here, 'legacy-content.json'), 'utf8'));
const bdir = path.join(here, 'batches');
const load = prefix => fs.readdirSync(bdir).filter(f => f.startsWith(prefix) && f.endsWith('.resolved.json')).sort()
  .flatMap(f => JSON.parse(fs.readFileSync(path.join(bdir, f), 'utf8')).map(p => ({ ...p, _file: f })));
const clean = p => Object.fromEntries(Object.entries(p).filter(([k]) => !k.startsWith('_')));

const pool = load('b');
const specialPlaces = load('s');
const bad = [...pool, ...specialPlaces].filter(p => !p._ok);
if (bad.length) { console.error('Unverified places (run verify.mjs):', bad.map(p => p.id).join(', ')); process.exit(1); }
const missingCont = [...pool, ...specialPlaces].filter(p => !cont(p));
if (missingCont.length) { console.error('Countries missing from CONTINENT:', [...new Set(missingCont.map(country))].join(', ')); process.exit(1); }
const ids = new Set(legacy.places.map(p => p.id));
for (const p of [...pool, ...specialPlaces]) { if (ids.has(p.id)) { console.error('duplicate id', p.id); process.exit(1); } ids.add(p.id); }

// ---- scheduler
function rng(seed) { let s = seed >>> 0; return () => ((s = (s * 1664525 + 1013904223) >>> 0) / 2 ** 32); }
const byIdL = new Map(legacy.places.map(p => [p.id, p]));
const legacyDaily = legacy.days.flatMap((d, i) => d.map(id => ({ ...byIdL.get(id), _day: i + 1 })));

// precompute "same location" neighbours (within REUSE_KM) among legacy daily + pool
const all = [...legacyDaily, ...pool];
const near = new Map(all.map(p => [p.id, all.filter(q => q !== p && km(p, q) < REUSE_KM).map(q => q.id)]));
const legacyDay = new Map(legacyDaily.map(p => [p.id, p._day]));

function schedule(seed) {
  const rand = rng(seed);
  const dayOf = new Map(legacyDay);
  const left = new Set(pool.map(p => p.id));
  const byId = new Map(pool.map(p => [p.id, p]));
  const days = [];
  const usedNear = id => near.get(id).filter(q => dayOf.has(q));
  for (let d = LEGACY_DAYS + 1; d <= DAYS; d++) {
    const today = new Array(SIZE).fill(null);
    const remainingDays = DAYS - d + 1;
    const sportLeft = {}, contLeft = {}, diffLeft = {};
    for (const id of left) { const p = byId.get(id); sportLeft[p.sport] = (sportLeft[p.sport] || 0) + 1; contLeft[cont(p)] = (contLeft[cont(p)] || 0) + 1; }
    for (const s of [3, 1, 2, 4, 0]) {
      const chosen = today.filter(Boolean);
      let best = null, bestScore = -1;
      for (const id of left) {
        const p = byId.get(id);
        if (!SLOT[s].includes(p.difficulty)) continue;
        if (s === 0 && p.difficulty === 2 && rand() < 0.5 && [...left].some(x => byId.get(x).difficulty === 1)) { /* prefer easy 1s in slot 1 */ }
        if (chosen.some(q => q.sport === p.sport)) continue;
        if (chosen.filter(q => cont(q) === cont(p)).length >= 2) continue;
        if (chosen.some(q => country(q) === country(p))) continue;
        const nb = usedNear(id);
        if (nb.length + 1 > MAX_REUSE) continue;
        if (nb.some(q => Math.abs(dayOf.get(q) - d) < MIN_GAP)) continue;
        if (nb.some(q => usedNear(q).length + 2 > MAX_REUSE)) continue;
        const score = (sportLeft[p.sport] || 0) / remainingDays + 1.5 * (contLeft[cont(p)] || 0) / remainingDays + (p.difficulty === 1 ? 1 : 0) + rand() * 0.8;
        if (score > bestScore) { bestScore = score; best = p; }
      }
      if (!best) return { fail: d };
      today[s] = best; left.delete(best.id); dayOf.set(best.id, d);
    }
    if (new Set(today.map(cont)).size < 3) return { fail: d };
    days.push(today.map(p => p.id));
  }
  return { days, left: [...left] };
}

let result = null, seed = seedArg;
let furthest = 0;
for (let t = 0; t < 600 && !result; t++, seed++) {
  const r = schedule(seed);
  if (r.days) result = { ...r, seed }; else furthest = Math.max(furthest, r.fail);
}
if (!result) { console.error('Could not schedule all days with the current pool; furthest day reached: ' + furthest); process.exit(1); }

const usedDaily = new Set(result.days.flat());
const specials = JSON.parse(fs.readFileSync(path.join(here, 'specials.json'), 'utf8'));
const out = {
  version: 1,
  places: [...legacy.places, ...pool.filter(p => usedDaily.has(p.id)).map(clean), ...specialPlaces.map(clean)],
  days: [...legacy.days, ...result.days],
  specials: [...legacy.specials.map(s => ({ ...s, isNew: false })), ...specials],
  packs: legacy.packs,
};

// ---- serialise in the house style: 2-space indent, id arrays on one line, coordinates with 4 decimals
function fmt(v, ind = '', key = '') {
  const pad = ind + '  ';
  if (Array.isArray(v)) {
    if (v.every(x => typeof x === 'string') && (key === 'placeIds' || key === 'day')) return '[' + v.map(x => JSON.stringify(x)).join(', ') + ']';
    if (!v.length) return '[]';
    return '[\n' + v.map(x => pad + fmt(x, pad, key === 'days' ? 'day' : '')).join(',\n') + '\n' + ind + ']';
  }
  if (v && typeof v === 'object') {
    return '{\n' + Object.entries(v).map(([k, x]) => pad + JSON.stringify(k) + ': ' +
      ((k === 'lat' || k === 'lon') ? x.toFixed(4) : fmt(x, pad, k))).join(',\n') + '\n' + ind + '}';
  }
  return JSON.stringify(v);
}
const text = fmt(out) + '\n';
const unused = result.left;
console.log(`seed ${result.seed}: ${out.places.length} places, ${out.days.length} days, ${out.specials.length} specials; ${unused.length} pool places left unscheduled${unused.length ? ': ' + unused.join(', ') : ''}`);
if (!dry) fs.writeFileSync(contentFile, text);
