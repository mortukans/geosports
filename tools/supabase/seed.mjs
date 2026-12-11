// Loads places, the Matchday schedule and Specials/packs from content.json into Supabase (upsert; safe to re-run).
//   node tools/supabase/seed.mjs
import { readFileSync } from 'node:fs';
import path from 'node:path';
import { ROOT, sql } from './api.mjs';

const c = JSON.parse(readFileSync(path.join(ROOT, 'app', 'GeoSports', 'Resources', 'content.json'), 'utf8'));
const q = (s) => `'${String(s).replace(/'/g, "''")}'`;
const arr = (a) => `array[${a.map(q).join(',')}]::text[]`;

const places = c.places.map(p => `(${q(p.id)},${q(p.sport)},${p.lat},${p.lon},${p.radiusKm ?? 10})`);
const days = c.days.map((d, i) => `(${i + 1},${arr(d)})`);
const sets = [...c.specials.map(s => `(${q(s.id)},'special',${arr(s.placeIds)})`), ...c.packs.map(p => `(${q(p.id)},'pack',${arr(p.placeIds)})`)];

const query = `
begin;
insert into public.places (id, sport, lat, lon, radius_km) values ${places.join(',\n')}
  on conflict (id) do update set sport = excluded.sport, lat = excluded.lat, lon = excluded.lon, radius_km = excluded.radius_km;
delete from public.days;
insert into public.days (number, place_ids) values ${days.join(',\n')};
insert into public.round_sets (id, kind, place_ids) values ${sets.join(',\n')}
  on conflict (id) do update set kind = excluded.kind, place_ids = excluded.place_ids;
commit;
select (select count(*) from public.places) places, (select count(*) from public.days) days, (select count(*) from public.round_sets) sets;`;
console.log(JSON.stringify(await sql(query)));
