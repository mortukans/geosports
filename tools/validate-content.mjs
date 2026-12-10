#!/usr/bin/env node
// GeoSports content validator. Plain Node, no dependencies.
// Usage: node tools/validate-content.mjs [path/to/content.json]
// Exits non-zero if any rule is violated.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const file = process.argv[2] || path.join(here, '..', 'app', 'GeoSports', 'Resources', 'content.json');

const SPORTS = ['Football', 'Tennis', 'Athletics', 'Olympics', 'Boxing', 'Formula 1', 'Cycling', 'Cricket', 'Rugby',
  'Basketball', 'Golf', 'Winter sports', 'Ice hockey', 'Swimming', 'Baseball', 'Motorsport', 'Other'];
const STYLES = ['ink', 'gold', 'paper', 'turf'];
const DAY_COUNT = 16;
const DAY_SIZE = 5;
const DAY1 = ['montevideo-1930', 'marathon-490bc', 'kinshasa-1974', 'mexico-city-1968', 'wimbledon-1877'];
// allowed difficulty per slot: easy, medium, medium, hard, crowd-pleaser
const DAY_DIFFICULTY = [[1, 2], [3], [3], [4, 5], [2]];
const PLACE_KEYS = ['id', 'sport', 'clue', 'answer', 'place', 'venue', 'year', 'lat', 'lon', 'radiusKm',
  'storyTitle', 'story', 'sourceName', 'sourceURL', 'difficulty'];

// Continent of the country named in the last comma-separated part of `place`.
// (Turkey is listed as Europe because the only Turkish venue is on Istanbul's European side.)
const CONTINENT = {
  'Uruguay': 'South America', 'Brazil': 'South America', 'Argentina': 'South America', 'Bolivia': 'South America',
  'Chile': 'South America', 'Colombia': 'South America', 'Peru': 'South America',
  'USA': 'North America', 'Canada': 'North America', 'Mexico': 'North America', 'Antigua and Barbuda': 'North America',
  'Cuba': 'North America', 'Jamaica': 'North America', 'Dominican Republic': 'North America',
  'UK': 'Europe', 'Isle of Man': 'Europe', 'Ireland': 'Europe', 'France': 'Europe', 'Monaco': 'Europe', 'Spain': 'Europe',
  'Portugal': 'Europe', 'Italy': 'Europe', 'Germany': 'Europe', 'Austria': 'Europe', 'Switzerland': 'Europe',
  'Belgium': 'Europe', 'Netherlands': 'Europe', 'Norway': 'Europe', 'Sweden': 'Europe', 'Finland': 'Europe',
  'Greece': 'Europe', 'Lithuania': 'Europe', 'Slovenia': 'Europe', 'Turkey': 'Europe',
  'DR Congo': 'Africa', 'South Africa': 'Africa', 'Sudan': 'Africa', 'Kenya': 'Africa', 'Senegal': 'Africa',
  'Egypt': 'Africa', 'Morocco': 'Africa', 'Rwanda': 'Africa',
  'Japan': 'Asia', 'South Korea': 'Asia', 'China': 'Asia', 'India': 'Asia', 'Sri Lanka': 'Asia', 'Singapore': 'Asia',
  'Philippines': 'Asia', 'Qatar': 'Asia',
  'Australia': 'Oceania', 'New Zealand': 'Oceania', 'Fiji': 'Oceania', 'French Polynesia': 'Oceania',
};

const errors = [];
const err = (where, msg) => errors.push(`${where}: ${msg}`);
const isStr = v => typeof v === 'string' && v.trim().length > 0;
const words = s => s.trim().split(/\s+/).filter(Boolean);
const KEBAB = /^[a-z0-9]+(-[a-z0-9]+)*$/;
const country = p => p.place.split(',').pop().trim();
const km = (a, b) => {
  const R = 6371, r = Math.PI / 180;
  const dLat = (b.lat - a.lat) * r, dLon = (b.lon - a.lon) * r;
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(a.lat * r) * Math.cos(b.lat * r) * Math.sin(dLon / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(h));
};

let raw, data;
try {
  raw = fs.readFileSync(file, 'utf8');
  data = JSON.parse(raw);
} catch (e) {
  console.error(`FAIL: cannot read or parse ${file}: ${e.message}`);
  process.exit(1);
}

if (data.version !== 1) err('root', 'version must be 1');
for (const k of ['places', 'days', 'specials', 'packs']) if (!Array.isArray(data[k])) err('root', `${k} must be an array`);
const places = Array.isArray(data.places) ? data.places : [];
const days = Array.isArray(data.days) ? data.days : [];
const specials = Array.isArray(data.specials) ? data.specials : [];
const packs = Array.isArray(data.packs) ? data.packs : [];

// ---- 4-decimal precision is checked on the raw text (JSON numbers drop trailing zeros once parsed)
const coordTokens = raw.match(/"(lat|lon)":\s*[^,\n}]+/g) || [];
if (coordTokens.length !== places.length * 2) err('root', `expected ${places.length * 2} lat/lon values in the file, found ${coordTokens.length}`);
for (const t of coordTokens) if (!/^"(lat|lon)":\s*-?\d{1,3}\.\d{4}$/.test(t)) err('coords', `not written with exactly 4 decimals: ${t}`);

// ---- places
const byId = new Map();
for (const [i, p] of places.entries()) {
  const w = `places[${i}] ${p && p.id ? p.id : '(no id)'}`;
  if (!p || typeof p !== 'object') { err(w, 'not an object'); continue; }
  for (const k of PLACE_KEYS) if (!(k in p)) err(w, `missing field "${k}"`);
  for (const k of Object.keys(p)) if (!PLACE_KEYS.includes(k)) err(w, `unknown field "${k}"`);

  if (!isStr(p.id) || !KEBAB.test(p.id)) err(w, 'id must be kebab-case');
  if (byId.has(p.id)) err(w, 'duplicate id'); else byId.set(p.id, p);
  if (!SPORTS.includes(p.sport)) err(w, `sport "${p.sport}" is not in the SPORTS list`);

  for (const k of ['clue', 'answer', 'place', 'venue', 'storyTitle', 'story', 'sourceName', 'sourceURL']) {
    if (!isStr(p[k])) err(w, `${k} must be a non-empty string`);
    else if (p[k] !== p[k].trim() || /\s{2,}|[\n\t]/.test(p[k])) err(w, `${k} has stray whitespace`);
  }
  if (typeof p.year !== 'string' || !/^(\d{4})?$/.test(p.year)) err(w, 'year must be a 4-digit string or ""');

  if (isStr(p.clue)) {
    if (p.clue.length > 110) err(w, `clue is ${p.clue.length} characters (max 110)`);
    if (!/[.?]$/.test(p.clue)) err(w, 'clue must end with a full stop or question mark');
    const body = p.clue.slice(0, -1).replace(/\b(a\.m\.|p\.m\.|St\.|vs\.|Sr\.|Jr\.|Dr\.|Mt\.)/g, '');
    if (/[.!?]\s+[A-Z'"‘“]/.test(body) || /!/.test(p.clue)) err(w, 'clue must be a single sentence');
    const clue = p.clue.toLowerCase();
    if (isStr(p.answer) && clue.includes(p.answer.toLowerCase())) err(w, `clue contains the answer "${p.answer}"`);
    if (isStr(p.place)) {
      for (const word of p.place.split(/[^\p{L}]+/u).filter(x => x.length > 3)) {
        if (clue.includes(word.toLowerCase())) err(w, `clue contains "${word}" from place "${p.place}"`);
      }
    }
  }
  if (isStr(p.story)) {
    const n = words(p.story).length;
    if (n < 40 || n > 70) err(w, `story has ${n} words (must be 40-70)`);
    if (p.story.includes('!')) err(w, 'story contains an exclamation mark');
    if (p.story.includes('—')) err(w, 'story contains an em dash');
    if (!/\d/.test(p.story)) err(w, 'story has no year or number');
    if (!/[.]$/.test(p.story)) err(w, 'story must end with a full stop');
    if (isStr(p.clue) && p.story.toLowerCase().includes(p.clue.toLowerCase().replace(/[.?]$/, ''))) err(w, 'story repeats the clue');
  }
  if (isStr(p.storyTitle) && p.storyTitle.length > 40) err(w, `storyTitle is ${p.storyTitle.length} characters (max 40)`);
  if (isStr(p.sourceURL)) {
    if (!p.sourceURL.startsWith('https://')) err(w, 'sourceURL must start with https://');
    try { new URL(p.sourceURL); } catch { err(w, 'sourceURL is not a valid URL'); }
    if (/\s/.test(p.sourceURL)) err(w, 'sourceURL contains whitespace');
  }

  if (typeof p.lat !== 'number' || !Number.isFinite(p.lat) || p.lat < -90 || p.lat > 90) err(w, 'lat must be a number in [-90, 90]');
  if (typeof p.lon !== 'number' || !Number.isFinite(p.lon) || p.lon < -180 || p.lon > 180) err(w, 'lon must be a number in [-180, 180]');
  if (p.lat === 0 && p.lon === 0) err(w, 'coordinates are (0, 0)');
  if (Math.abs(p.lat) < 0.01 && Math.abs(p.lon) < 0.01) err(w, 'coordinates are suspiciously close to (0, 0)');
  if (typeof p.radiusKm !== 'number' || !(p.radiusKm >= 10 && p.radiusKm <= 150)) err(w, 'radiusKm must be between 10 and 150');
  if (!Number.isInteger(p.difficulty) || p.difficulty < 1 || p.difficulty > 5) err(w, 'difficulty must be an integer 1-5');
  if (isStr(p.place) && !CONTINENT[country(p)]) err(w, `country "${country(p)}" is not in the validator's CONTINENT table`);
}

// ---- references: every id exists, every place used exactly once
const uses = new Map();
const use = (id, where) => {
  if (!byId.has(id)) { err(where, `unknown place id "${id}"`); return; }
  uses.set(id, [...(uses.get(id) || []), where]);
};

// ---- days
if (days.length !== DAY_COUNT) err('days', `expected ${DAY_COUNT} days, found ${days.length}`);
const dailyIds = [];
for (const [d, day] of days.entries()) {
  const w = `days[${d}] (day ${d + 1})`;
  if (!Array.isArray(day) || day.length !== DAY_SIZE) { err(w, `must list exactly ${DAY_SIZE} place ids`); continue; }
  day.forEach(id => { use(id, w); dailyIds.push(id); });
  const ps = day.map(id => byId.get(id)).filter(Boolean);
  if (ps.length !== DAY_SIZE) continue;
  const sports = new Set(ps.map(p => p.sport));
  if (sports.size !== DAY_SIZE) err(w, `needs ${DAY_SIZE} different sports, got: ${ps.map(p => p.sport).join(', ')}`);
  const continents = new Set(ps.map(p => CONTINENT[country(p)]).filter(Boolean));
  if (continents.size < 3) err(w, `answers must span at least 3 continents, got: ${[...continents].join(', ')}`);
  ps.forEach((p, i) => {
    if (!DAY_DIFFICULTY[i].includes(p.difficulty)) err(w, `slot ${i + 1} (${p.id}) has difficulty ${p.difficulty}, expected ${DAY_DIFFICULTY[i].join(' or ')}`);
  });
}
if (days[0] && JSON.stringify(days[0]) !== JSON.stringify(DAY1)) err('days[0]', `day 1 must be exactly ${DAY1.join(', ')}`);
if (dailyIds.length !== DAY_COUNT * DAY_SIZE) err('days', `expected ${DAY_COUNT * DAY_SIZE} daily places, found ${dailyIds.length}`);

// no venue twice among the daily places (same venue string, or two points closer than 250 m)
const daily = dailyIds.map(id => byId.get(id)).filter(Boolean);
for (let i = 0; i < daily.length; i++) {
  for (let j = i + 1; j < daily.length; j++) {
    const a = daily[i], b = daily[j];
    if (a.venue.toLowerCase() === b.venue.toLowerCase()) err('days', `same venue used twice: ${a.id} and ${b.id}`);
    else if (km(a, b) < 0.25) err('days', `daily places ${a.id} and ${b.id} are less than 250 m apart (same venue?)`);
  }
}

// ---- specials
const groupIds = new Set();
for (const [i, s] of specials.entries()) {
  const w = `specials[${i}] ${s && s.id ? s.id : '(no id)'}`;
  if (!s || typeof s !== 'object') { err(w, 'not an object'); continue; }
  if (!isStr(s.id) || !KEBAB.test(s.id)) err(w, 'id must be kebab-case');
  if (groupIds.has(s.id)) err(w, 'duplicate id'); groupIds.add(s.id);
  for (const k of ['title', 'dateLine', 'blurb', 'meta', 'poster']) if (!isStr(s[k])) err(w, `${k} must be a non-empty string`);
  if (!SPORTS.includes(s.sport)) err(w, `sport "${s.sport}" is not in the SPORTS list`);
  if (!STYLES.includes(s.style)) err(w, `style must be one of ${STYLES.join(', ')}`);
  if (isStr(s.poster) && s.poster.length > 5) err(w, 'poster must be at most 5 characters');
  if (typeof s.isNew !== 'boolean') err(w, 'isNew must be a boolean');
  if (!Array.isArray(s.placeIds) || s.placeIds.length < 5 || s.placeIds.length > 10) { err(w, 'placeIds must list 5-10 ids'); continue; }
  if (new Set(s.placeIds).size !== s.placeIds.length) err(w, 'placeIds contains a duplicate');
  s.placeIds.forEach(id => use(id, w));
  const ps = s.placeIds.map(id => byId.get(id)).filter(Boolean);
  for (const p of ps) if (p.sport !== s.sport) err(w, `${p.id} has sport "${p.sport}", special is "${s.sport}"`);
  if (!Array.isArray(s.teasers) || s.teasers.length < 3 || s.teasers.length > 4 || !s.teasers.every(isStr)) err(w, 'teasers must be 3-4 non-empty strings');
  else for (const t of s.teasers) for (const p of ps) {
    if (t.toLowerCase().includes(p.answer.toLowerCase())) err(w, `teaser "${t}" names the answer "${p.answer}"`);
  }
}

// ---- packs
for (const [i, k] of packs.entries()) {
  const w = `packs[${i}] ${k && k.id ? k.id : '(no id)'}`;
  if (!k || typeof k !== 'object') { err(w, 'not an object'); continue; }
  if (!isStr(k.id) || !KEBAB.test(k.id)) err(w, 'id must be kebab-case');
  if (groupIds.has(k.id)) err(w, 'duplicate id'); groupIds.add(k.id);
  for (const f of ['title', 'sub']) if (!isStr(k[f])) err(w, `${f} must be a non-empty string`);
  if (typeof k.isSample !== 'boolean') err(w, 'isSample must be a boolean');
  if (!Array.isArray(k.placeIds) || k.placeIds.length !== 5) { err(w, 'placeIds must list exactly 5 ids'); continue; }
  if (new Set(k.placeIds).size !== k.placeIds.length) err(w, 'placeIds contains a duplicate');
  k.placeIds.forEach(id => use(id, w));
}

for (const p of places) {
  const u = uses.get(p.id) || [];
  if (u.length === 0) err(`place ${p.id}`, 'is not referenced by any day, special or pack');
  if (u.length > 1) err(`place ${p.id}`, `is referenced ${u.length} times (${u.join('; ')})`);
}

// ---- report
if (errors.length) {
  for (const e of errors) console.error('  - ' + e);
  console.error(`FAIL: ${errors.length} problem(s) in ${path.basename(file)}`);
  process.exit(1);
}
console.log(`OK: ${places.length} places, ${days.length} days, ${specials.length} specials, ${packs.length} packs - all checks passed`);
