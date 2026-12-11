// Supabase Management API helper. Token: SUPABASE_ACCESS_TOKEN or .secrets/supabase-access-token (never committed).
// Project ref: .secrets/supabase-ref (written by setup.mjs).
import { readFileSync, existsSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

export const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const secret = (name) => { const f = path.join(ROOT, '.secrets', name); return existsSync(f) ? readFileSync(f, 'utf8').trim() : null; };

export const TOKEN = process.env.SUPABASE_ACCESS_TOKEN ?? secret('supabase-access-token');
export const REF = process.env.SUPABASE_REF ?? secret('supabase-ref');
if (!TOKEN) throw new Error('No Supabase access token: put it in .secrets/supabase-access-token');

export async function api(method, p, body) {
  const res = await fetch(`https://api.supabase.com/v1${p}`, {
    method, headers: { Authorization: `Bearer ${TOKEN}`, 'Content-Type': 'application/json' },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  let json; try { json = text ? JSON.parse(text) : null; } catch { json = text; }
  if (!res.ok) throw new Error(`${method} ${p} → ${res.status}: ${typeof json === 'string' ? json : JSON.stringify(json)}`.slice(0, 900));
  return json;
}

export const sql = (query) => api('POST', `/projects/${REF}/database/query`, { query });
