// Adds places and Specials/packs that are in content.json but not yet in Supabase. Existing rows and the Matchday
// schedule are never touched. Uses the project's service key, so it works without a management token (see seed.mjs).
//   node tools/supabase/seed-new.mjs
import { readFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const secret = (f) => readFileSync(path.join(ROOT, '.secrets', f), 'utf8').trim();
const key = secret('supabase-service-key'), base = `https://${secret('supabase-ref')}.supabase.co/rest/v1`;
const c = JSON.parse(readFileSync(path.join(ROOT, 'app', 'GeoSports', 'Resources', 'content.json'), 'utf8'));

async function add(table, rows) {
  const r = await fetch(`${base}/${table}?on_conflict=id`, { method: 'POST', body: JSON.stringify(rows),
    headers: { apikey: key, Authorization: `Bearer ${key}`, 'Content-Type': 'application/json', Prefer: 'resolution=ignore-duplicates,return=representation' } });
  const body = await r.text();
  if (!r.ok) throw new Error(`${table} ${r.status}: ${body.slice(0, 300)}`);
  console.log(table, 'added', JSON.parse(body).map(x => x.id).join(', ') || 'nothing');
}
await add('places', c.places.map(p => ({ id: p.id, sport: p.sport, lat: p.lat, lon: p.lon, radius_km: p.radiusKm ?? 10 })));
await add('round_sets', [...c.specials.map(s => ({ id: s.id, kind: 'special', place_ids: s.placeIds })), ...c.packs.map(p => ({ id: p.id, kind: 'pack', place_ids: p.placeIds }))]);
