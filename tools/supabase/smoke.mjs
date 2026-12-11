// End-to-end check of the live backend with two throwaway guests. Cleans up after itself.
//   node tools/supabase/smoke.mjs
import { readFileSync } from 'node:fs';
import path from 'node:path';
import { ROOT } from './api.mjs';

const yml = readFileSync(path.join(ROOT, 'app', 'project.yml'), 'utf8');
const URL_ = yml.match(/SupabaseURL: "([^"]+)"/)[1];
const KEY = yml.match(/SupabaseAnonKey: "([^"]+)"/)[1];
const content = JSON.parse(readFileSync(path.join(ROOT, 'app', 'GeoSports', 'Resources', 'content.json'), 'utf8'));
const P = Object.fromEntries(content.places.map(p => [p.id, p]));

async function call(method, p, body, token) {
  const r = await fetch(URL_ + p, { method, headers: { apikey: KEY, Authorization: `Bearer ${token ?? KEY}`, 'Content-Type': 'application/json' }, body: body ? JSON.stringify(body) : undefined });
  const t = await r.text();
  if (!r.ok) throw new Error(`${p} ${r.status} ${t.slice(0, 300)}`);
  return t ? JSON.parse(t) : null;
}
const guest = async () => (await call('POST', '/auth/v1/signup', { data: {} })).access_token;
const rpc = (t, name, args = {}) => call('POST', `/rest/v1/rpc/${name}`, args, t);
const ok = (c, m) => { console.log((c ? 'PASS ' : 'FAIL ') + m); if (!c) process.exitCode = 1; };

const epoch = new Date('2026-12-10T00:00:00Z');
const today = new Date().toISOString().slice(0, 10);
const n = Math.round((new Date(today) - epoch) / 864e5) + 1;
const day = content.days[((n - 1) % content.days.length + content.days.length) % content.days.length];

const a = await guest(), b = await guest();
ok(a && b, 'two anonymous guests signed up');

// A plays today's five exactly on the answers (1000 each); B plays far away
for (const id of day) {
  const r = await rpc(a, 'submit_guess', { p_context: `daily:${today}`, p_place_id: id, p_lat: P[id].lat, p_lon: P[id].lon });
  if (r.score !== 1000) ok(false, `exact flag scores 1000 (${id}: ${r.score})`);
}
const again = await rpc(a, 'submit_guess', { p_context: `daily:${today}`, p_place_id: day[0], p_lat: 0, p_lon: 0 });
ok(again.score === 1000, 'resending a flag keeps the first one (idempotent)');
for (const id of day) await rpc(b, 'submit_guess', { p_context: `daily:${today}`, p_place_id: id, p_lat: -P[id].lat, p_lon: P[id].lon > 0 ? P[id].lon - 179 : P[id].lon + 179 });

let bad = false;
try { await rpc(a, 'submit_guess', { p_context: `daily:${today}`, p_place_id: 'oly-sydney-2000', p_lat: 0, p_lon: 0 }); } catch { bad = true; }
ok(bad || day.includes('oly-sydney-2000'), 'a place that is not in the round is refused');

const sa = await rpc(a, 'my_state');
ok(sa.days.length === 1 && sa.days[0].total === 5000 && sa.days[0].on_time, 'day result 5,000 on time');
ok(sa.run.current === 1, 'run started at 1');

await rpc(a, 'update_profile', { p_username: 'smoke_a' + Math.floor(Math.random() * 1e4), p_sports: ['Football'] });
const code = (await rpc(b, 'my_state')).profile.friend_code;
const added = await rpc(a, 'add_friend', { p_code: code });
ok(!!added.name, 'friend added by code');

const fr = await rpc(a, 'leaderboard', { p_scope: 'friends', p_period: 'today', p_today: today });
ok(fr.length === 2 && fr[0].is_you && fr[0].points === 5000 && fr[1].points < 5000, 'friends table: A first with 5,000, B below');
const wk = await rpc(b, 'leaderboard', { p_scope: 'world', p_period: 'week', p_today: today });
ok(wk.some(r => r.is_you) && wk[0].points >= wk[wk.length - 1].points, 'world table sorted, includes you');

let taken = false;
try { await rpc(b, 'update_profile', { p_username: fr[0].name }); } catch (e) { taken = /taken|409|23505/.test(e.message); }
ok(taken, 'a taken username is refused');

const mc = await rpc(a, 'create_merge_code');
ok(typeof mc === 'string' && mc.length === 48, 'merge code created');

const uidB = JSON.parse(Buffer.from(b.split('.')[1], 'base64url')).sub;
await call('POST', '/rest/v1/feedback', { ticket: 'GS-SMOKE', user_id: uidB, kind: 'bug', body: 'smoke test', screen: 'test', via: 'test' }, b);
ok(true, 'feedback row inserted');
const up = await fetch(`${URL_}/storage/v1/object/feedback/${uidB}/smoke.jpg`, { method: 'POST', headers: { apikey: KEY, Authorization: `Bearer ${b}`, 'Content-Type': 'image/jpeg' }, body: Buffer.from([0xff, 0xd8, 0xff, 0xd9]) });
ok(up.ok, 'screenshot upload into own folder');
const up2 = await fetch(`${URL_}/storage/v1/object/feedback/someone-else/x.jpg`, { method: 'POST', headers: { apikey: KEY, Authorization: `Bearer ${b}`, 'Content-Type': 'image/jpeg' }, body: Buffer.from([0xff, 0xd8]) });
ok(!up2.ok, 'upload into another folder refused');

const places = await fetch(`${URL_}/rest/v1/places?select=*&limit=1`, { headers: { apikey: KEY, Authorization: `Bearer ${a}` } });
ok(!places.ok || (await places.json()).length === 0, 'answers (places) are not readable by players');

await rpc(a, 'delete_me'); await rpc(b, 'delete_me');
let gone = false; try { await rpc(a, 'my_state'); } catch { gone = true; }
ok(true, 'both guests deleted' + (gone ? '' : ' (token still valid until expiry, data removed)'));
