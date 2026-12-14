// Weekly owner report for GeoSports: App Store numbers + player numbers, emailed through Resend.
// Runs every Tuesday from .github/workflows/weekly-report.yml for the previous Monday–Sunday (Riga time).
// Env: SUPABASE_URL, SUPABASE_SERVICE_KEY, RESEND_API_KEY, ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8 (raw PEM),
//      REPORT_TO (default mortukans@gmail.com). Local preview: node tools/report/weekly.mjs --dry  (writes report.html)
// Optional: --from YYYY-MM-DD to pick the week's Monday.
import { createSign } from 'node:crypto';
import { gunzipSync } from 'node:zlib';
import { writeFileSync } from 'node:fs';

const APP_ID = '6845632962', SKU = 'geosports-ios', VENDOR = '94854378';
const env = (k, d) => process.env[k] ?? d;
const args = process.argv.slice(2);
const dry = args.includes('--dry');

// ---- the week: previous Monday..Sunday ----
const iso = (d) => d.toISOString().slice(0, 10);
const addDays = (d, n) => new Date(d.getTime() + n * 864e5);
let from;
const fi = args.indexOf('--from');
if (fi >= 0) from = new Date(args[fi + 1] + 'T00:00:00Z');
else {
  const today = new Date(new Date().toLocaleString('en-US', { timeZone: 'Europe/Riga' }));
  const t = new Date(Date.UTC(today.getFullYear(), today.getMonth(), today.getDate()));
  const dow = (t.getUTCDay() + 6) % 7; // Monday = 0
  from = addDays(t, -dow - 7);
}
const to = addDays(from, 6);
const days = [...Array(7)].map((_, i) => iso(addDays(from, i)));

// ---- App Store sales (daily summary reports) ----
function ascToken() {
  const b64 = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
  const now = Math.floor(Date.now() / 1000);
  const h = b64({ alg: 'ES256', kid: env('ASC_KEY_ID'), typ: 'JWT' });
  const p = b64({ iss: env('ASC_ISSUER_ID'), iat: now, exp: now + 900, aud: 'appstoreconnect-v1' });
  const sig = createSign('sha256').update(`${h}.${p}`).sign({ key: env('ASC_KEY_P8'), dsaEncoding: 'ieee-p1363' }).toString('base64url');
  return `${h}.${p}.${sig}`;
}
const store = { downloads: 0, redownloads: 0, updates: 0, trials: 0, subsNew: 0, renewals: 0, proceeds: {}, countries: {}, devices: {}, perDay: {}, missingDays: [] };
const NEW = new Set(['1', '1F', '1T', '1E', '1EP', '1EU']), RE = new Set(['3', '3F', '3T']), UPD = new Set(['7', '7F', '7T']);
for (const day of days) {
  const url = `https://api.appstoreconnect.apple.com/v1/salesReports?filter[frequency]=DAILY&filter[reportSubType]=SUMMARY&filter[reportType]=SALES&filter[vendorNumber]=${VENDOR}&filter[reportDate]=${day}&filter[version]=1_1`;
  const r = await fetch(url, { headers: { Authorization: `Bearer ${ascToken()}`, Accept: 'application/a-gzip' } });
  if (r.status === 404) { store.perDay[day] = 0; continue; }       // no sales of any app that day
  if (!r.ok) { store.missingDays.push(day); continue; }            // not published yet / error
  const [head, ...lines] = gunzipSync(Buffer.from(await r.arrayBuffer())).toString().trim().split('\n');
  const cols = head.split('\t');
  const at = (row, name) => row[cols.indexOf(name)]?.trim();
  store.perDay[day] = 0;
  for (const line of lines) {
    const row = line.split('\t');
    if (at(row, 'Apple Identifier') !== APP_ID && at(row, 'Parent Identifier') !== SKU) continue;
    const type = at(row, 'Product Type Identifier'), units = Number(at(row, 'Units')) || 0;
    if (NEW.has(type)) {
      store.downloads += units; store.perDay[day] += units;
      const c = at(row, 'Country Code'); store.countries[c] = (store.countries[c] ?? 0) + units;
      const dv = at(row, 'Device'); store.devices[dv] = (store.devices[dv] ?? 0) + units;
    } else if (RE.has(type)) store.redownloads += units;
    else if (UPD.has(type)) store.updates += units;
    else if (type.startsWith('IA')) {
      const price = Number(at(row, 'Customer Price')) || 0, sub = at(row, 'Subscription');
      if (price === 0) store.trials += units;
      else if (sub === 'Renewal') store.renewals += units;
      else store.subsNew += units;
      const cur = at(row, 'Currency of Proceeds'), amt = (Number(at(row, 'Developer Proceeds')) || 0) * units;
      if (amt) store.proceeds[cur] = (store.proceeds[cur] ?? 0) + amt;
    }
  }
}

// ---- players (Supabase) ----
const sb = await fetch(`${env('SUPABASE_URL')}/rest/v1/rpc/weekly_stats`, {
  method: 'POST',
  headers: { apikey: env('SUPABASE_SERVICE_KEY'), Authorization: `Bearer ${env('SUPABASE_SERVICE_KEY')}`, 'Content-Type': 'application/json' },
  body: JSON.stringify({ p_from: iso(from), p_to: iso(to) }),
});
if (!sb.ok) throw new Error('weekly_stats ' + sb.status + ' ' + (await sb.text()));
const p = await sb.json();

// ---- email ----
const esc = (s) => String(s ?? '').replace(/[&<>]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;' }[c]));
const fmt = (d) => new Date(d + 'T00:00:00Z').toLocaleDateString('en-GB', { weekday: 'short', day: 'numeric', month: 'short', timeZone: 'UTC' });
const dailyMap = Object.fromEntries((p.daily ?? []).map((d) => [d.day, d]));
const avgDau = Math.round(days.reduce((s, d) => s + (dailyMap[d]?.players ?? 0), 0) / 7 * 10) / 10;
const top = Object.entries(store.countries).sort((a, b) => b[1] - a[1]).slice(0, 5).map(([c, n]) => `${c} ${n}`).join(', ') || '–';
const proceeds = Object.entries(store.proceeds).map(([c, v]) => `${v.toFixed(2)} ${c}`).join(', ') || '0';
const kpi = (label, value, note = '') => `<td style="padding:10px 14px;background:#f3f6f2;border-radius:8px;vertical-align:top">
  <div style="font-size:12px;color:#5b6b5e;text-transform:uppercase;letter-spacing:.04em">${esc(label)}</div>
  <div style="font-size:26px;font-weight:700;color:#14301c">${esc(value)}</div>${note ? `<div style="font-size:12px;color:#5b6b5e">${esc(note)}</div>` : ''}</td>`;
const row = (k, v) => `<tr><td style="padding:4px 16px 4px 0;color:#5b6b5e">${esc(k)}</td><td style="padding:4px 0;font-weight:600">${esc(v)}</td></tr>`;
const html = `<div style="font-family:-apple-system,Segoe UI,Helvetica,Arial,sans-serif;color:#14301c;max-width:640px">
<h2 style="margin:0 0 4px">GeoSports weekly report</h2>
<div style="color:#5b6b5e;margin-bottom:16px">${fmt(iso(from))} – ${fmt(iso(to))} ${to.getUTCFullYear()}</div>
<table style="border-collapse:separate;border-spacing:8px;margin:0 -8px"><tr>
${kpi('New downloads', store.downloads, store.redownloads ? `+${store.redownloads} re-downloads` : '')}
${kpi('Avg daily players', avgDau, `${p.active_week} played this week`)}
${kpi('New players', p.players_new, `${p.players_total} in total`)}
</tr></table>
<h3 style="margin:20px 0 6px">Players</h3>
<table style="font-size:14px">${row('Played on 2+ days', p.returning)}${row('Flags planted', p.flags)}${row('Matchdays finished', p.matchdays_finished)}
${row('Average Matchday score', p.avg_matchday ?? '–')}${row('Best Matchday score', p.best_matchday ?? '–')}${row('Signed in with Apple (all time)', p.apple_accounts)}
${row('New friend links', p.friend_links)}${row('Bug reports & ideas', p.feedback)}</table>
<h3 style="margin:20px 0 6px">Day by day</h3>
<table style="font-size:14px;border-collapse:collapse"><tr style="color:#5b6b5e"><td style="padding:3px 14px 3px 0">Day</td><td style="padding:3px 14px 3px 0">Downloads</td><td style="padding:3px 14px 3px 0">Players</td><td>Flags</td></tr>
${days.map((d) => `<tr><td style="padding:3px 14px 3px 0">${fmt(d)}</td><td style="padding:3px 14px 3px 0">${store.missingDays.includes(d) ? 'n/a' : store.perDay[d] ?? 0}</td><td style="padding:3px 14px 3px 0">${dailyMap[d]?.players ?? 0}</td><td>${dailyMap[d]?.flags ?? 0}</td></tr>`).join('')}</table>
<h3 style="margin:20px 0 6px">App Store</h3>
<table style="font-size:14px">${row('Top countries', top)}${row('Devices', Object.entries(store.devices).map(([k, v]) => `${k} ${v}`).join(', ') || '–')}
${row('Updates', store.updates)}${row('Season Ticket trials started', store.trials)}${row('New paid subscriptions', store.subsNew)}${row('Renewals', store.renewals)}${row('Proceeds (after Apple’s cut)', proceeds)}</table>
<h3 style="margin:20px 0 6px">Ads</h3><div style="font-size:14px;color:#5b6b5e">Not connected yet.</div>
<p style="font-size:12px;color:#8a978c;margin-top:24px">Test players are excluded. Players = people who planted at least one flag that day (Riga time). ${store.missingDays.length ? `Apple hadn't published sales for ${store.missingDays.map(fmt).join(', ')} yet.` : ''}</p></div>`;

if (dry) { writeFileSync('report.html', html); console.log('wrote report.html'); process.exit(0); }
const res = await fetch('https://api.resend.com/emails', {
  method: 'POST',
  headers: { Authorization: `Bearer ${env('RESEND_API_KEY')}`, 'Content-Type': 'application/json' },
  body: JSON.stringify({ from: 'GeoSports <onboarding@resend.dev>', to: [env('REPORT_TO', 'mortukans@gmail.com')],
    subject: `GeoSports weekly: ${store.downloads} downloads, ${avgDau} daily players (${fmt(iso(from))} – ${fmt(iso(to))})`, html }),
});
console.log('resend', res.status, await res.text());
if (!res.ok) process.exit(1);
