// Shared helpers for the GeoSports content tools (Node 18+, no dependencies).
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { fileURLToPath } from 'node:url';

export const here = path.dirname(fileURLToPath(import.meta.url));
export const root = path.join(here, '..', '..');
export const contentFile = path.join(root, 'app', 'GeoSports', 'Resources', 'content.json');
// Fetched Wikipedia data is cached outside the repo (it is untrusted page data, never executed).
export const cacheDir = process.env.GEOSPORTS_WIKI_CACHE || path.join(os.tmpdir(), 'geosports-wiki-cache');

const UA = 'GeoSportsContentCheck/1.0 (offline content verification script)';
const API = 'https://en.wikipedia.org/w/api.php';

// ---- batch file format -------------------------------------------------------
// Blocks separated by blank lines. First line:
//   id | sport | difficulty | radiusKm | answer | place | venue | year | sourceTitle | coordTitle(optional)
// then lines starting with  C: clue   T: storyTitle   S: story   V: check; check; ...
// Lines starting with # are comments. A block whose first line starts with "-" is skipped (dropped).
export function parseBatch(text, file = '') {
  const out = [];
  const blocks = text.replace(/\r/g, '').split(/\n\s*\n/).map(b => b.split('\n').filter(l => !l.startsWith('#')).join('\n').trim()).filter(Boolean);
  for (const b of blocks) {
    const lines = b.split('\n');
    if (lines[0].startsWith('-')) continue;
    const head = lines[0].split('|').map(s => s.trim());
    if (head.length < 9) throw new Error(`${file}: bad header: ${lines[0]}`);
    const [id, sport, diff, radius, answer, place, venue, year, src, coord] = head;
    const p = { id, sport, difficulty: Number(diff), radiusKm: Number(radius), answer, place, venue, year, src, coord: coord || src, checks: [] };
    for (const l of lines.slice(1)) {
      const m = l.match(/^([CTSV]):\s*(.*)$/);
      if (!m) throw new Error(`${file} ${id}: bad line: ${l}`);
      if (m[1] === 'C') p.clue = m[2].trim();
      if (m[1] === 'T') p.storyTitle = m[2].trim();
      if (m[1] === 'S') p.story = m[2].trim();
      if (m[1] === 'V') p.checks.push(...m[2].split(';').map(s => s.trim()).filter(Boolean));
    }
    const prev = out.findIndex(x => x.id === p.id);
    if (prev >= 0) out.splice(prev, 1); // a later block with the same id replaces the earlier one
    out.push(p);
  }
  return out;
}

export const norm = s => s.normalize('NFKD').replace(/[̀-ͯ]/g, '')
  .replace(/[‐-―−]/g, '-').replace(/[‘’ʼ`]/g, "'").replace(/[“”]/g, '"')
  .replace(/ |&nbsp;/g, ' ').toLowerCase().replace(/\s+/g, ' ');
// number-insensitive variant: drops thousands separators ("149,415" == "149415")
export const normNum = s => norm(s).replace(/(\d),(?=\d{3}\b)/g, '$1');

const sleep = ms => new Promise(r => setTimeout(r, ms));
const safe = t => t.replace(/[^A-Za-z0-9_-]+/g, c => '%' + [...Buffer.from(c)].map(x => x.toString(16)).join('%'));

async function api(params) {
  const url = API + '?' + new URLSearchParams({ format: 'json', formatversion: '2', redirects: '1', ...params });
  for (let attempt = 0; attempt < 8; attempt++) {
    try {
      const r = await fetch(url, { headers: { 'User-Agent': UA } });
      if (r.status === 429 || r.status >= 500) { await sleep(1000 * (Number(r.headers.get('retry-after')) || 5) + 500); continue; }
      return await r.json();
    } catch (e) { await sleep(1500 * (attempt + 1)); }
  }
  throw new Error('fetch failed: ' + url);
}

// Returns { title, url, lat, lon, text } for an English Wikipedia article (cached).
export async function article(title) {
  fs.mkdirSync(cacheDir, { recursive: true });
  const f = path.join(cacheDir, safe(title) + '.json');
  if (fs.existsSync(f)) return JSON.parse(fs.readFileSync(f, 'utf8'));
  const a = await api({ action: 'query', prop: 'coordinates|info|extracts|revisions', rvprop: 'content', rvslots: 'main', inprop: 'url', explaintext: '1', coprimary: 'primary', titles: title.replace(/_/g, ' ') });
  const pg = a.query && a.query.pages && a.query.pages[0];
  if (!pg || pg.missing || pg.invalid) { const res = { title, missing: true }; fs.writeFileSync(f, JSON.stringify(res)); return res; }
  const rev = pg.revisions && pg.revisions[0];
  const wikitext = (rev && rev.slots && rev.slots.main && rev.slots.main.content) || '';
  const co = pg.coordinates && pg.coordinates[0];
  const res = {
    title: pg.title,
    url: pg.canonicalurl || 'https://en.wikipedia.org/wiki/' + encodeURIComponent(pg.title.replace(/ /g, '_')).replace(/%2C/g, ',').replace(/%3A/g, ':').replace(/%2F/g, '/').replace(/%27/g, "'").replace(/%28/g, '(').replace(/%29/g, ')'),
    lat: co ? co.lat : null, lon: co ? co.lon : null,
    text: (pg.extract || '') + '\n' + wikitext.replace(/\[\[(?:[^|\]]*\|)?([^\]]*)\]\]/g, '$1').replace(/'''?/g, ''),
  };
  fs.writeFileSync(f, JSON.stringify(res));
  await sleep(1100);
  return res;
}

export const km = (a, b) => {
  const R = 6371, r = Math.PI / 180;
  const dLat = (b.lat - a.lat) * r, dLon = (b.lon - a.lon) * r;
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(a.lat * r) * Math.cos(b.lat * r) * Math.sin(dLon / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(h));
};

// Fallback: first {{coord|...}} template in the article wikitext (usually the infobox coordinates).
export function coordFromWikitext(text) {
  const m = /\{\{\s*coord\s*\|([^}]*)\}\}/i.exec(text || '');
  if (!m) return null;
  const parts = m[1].split('|').map(s => s.trim()).filter(s => s && !s.includes('='));
  const ns = parts.findIndex(x => /^[NS]$/i.test(x));
  const ew = parts.findIndex(x => /^[EW]$/i.test(x));
  const dms = a => a.reduce((acc, v, i) => acc + Number(v) / [1, 60, 3600][i], 0);
  let lat, lon;
  if (ns > 0 && ew > ns) {
    lat = dms(parts.slice(0, ns)) * (/S/i.test(parts[ns]) ? -1 : 1);
    lon = dms(parts.slice(ns + 1, ew)) * (/W/i.test(parts[ew]) ? -1 : 1);
  } else {
    lat = Number(parts[0]); lon = Number(parts[1]);
  }
  return Number.isFinite(lat) && Number.isFinite(lon) ? { lat, lon } : null;
}
