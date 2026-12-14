// account — Sign in with Apple token handling and account deletion.
//   POST { action: "apple-code", code }  after Sign in with Apple: exchanges the one-time authorization code
//                                        for a refresh token and keeps it server-side (apple_tokens).
//   POST { action: "delete" }            revokes the Apple token (if any), then deletes the account.
// The caller is the signed-in player (JWT verified by the platform; the user id comes from the token).
import { createClient } from "jsr:@supabase/supabase-js@2";

const TEAM_ID = Deno.env.get("APPLE_TEAM_ID")!;
const KEY_ID = Deno.env.get("APPLE_KEY_ID")!;
const CLIENT_ID = Deno.env.get("APPLE_CLIENT_ID") ?? "lv.geosports.app";
const PRIVATE_KEY = Deno.env.get("APPLE_PRIVATE_KEY")!;

const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false },
});

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

const b64url = (data: ArrayBuffer | Uint8Array | string) => {
  const bytes = typeof data === "string" ? new TextEncoder().encode(data) : new Uint8Array(data);
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
};

// Apple's client secret: an ES256 JWT signed with the Sign in with Apple key, valid 5 minutes.
async function clientSecret(): Promise<string> {
  const pem = PRIVATE_KEY.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey("pkcs8", der, { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  const now = Math.floor(Date.now() / 1000);
  const head = b64url(JSON.stringify({ alg: "ES256", kid: KEY_ID }));
  const body = b64url(JSON.stringify({ iss: TEAM_ID, iat: now, exp: now + 300, aud: "https://appleid.apple.com", sub: CLIENT_ID }));
  const sig = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, new TextEncoder().encode(`${head}.${body}`));
  return `${head}.${body}.${b64url(sig)}`;
}

async function apple(path: string, params: Record<string, string>) {
  const form = new URLSearchParams({ client_id: CLIENT_ID, client_secret: await clientSecret(), ...params });
  const res = await fetch(`https://appleid.apple.com/auth/${path}`, {
    method: "POST", headers: { "Content-Type": "application/x-www-form-urlencoded" }, body: form,
  });
  const text = await res.text();
  return { ok: res.ok, status: res.status, data: text ? JSON.parse(text) : {} };
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "POST only" }, 405);
  const jwt = (req.headers.get("Authorization") ?? "").replace(/^Bearer /, "");
  const { data: who, error } = await admin.auth.getUser(jwt);
  if (error || !who?.user) return json({ error: "not signed in" }, 401);
  const uid = who.user.id;
  const body = await req.json().catch(() => ({}));

  if (body.action === "apple-code") {
    if (typeof body.code !== "string" || !body.code) return json({ error: "code missing" }, 400);
    const r = await apple("token", { grant_type: "authorization_code", code: body.code });
    if (!r.ok || !r.data.refresh_token) return json({ error: "apple token exchange failed", status: r.status, apple: r.data?.error ?? null }, 502);
    await admin.from("apple_tokens").upsert({ user_id: uid, refresh_token: r.data.refresh_token, updated_at: new Date().toISOString() });
    return json({ stored: true });
  }

  if (body.action === "delete") {
    let revoked = false;
    const { data: row } = await admin.from("apple_tokens").select("refresh_token").eq("user_id", uid).maybeSingle();
    if (row?.refresh_token) {
      const r = await apple("revoke", { token: row.refresh_token, token_type_hint: "refresh_token" });
      revoked = r.ok;
    }
    await admin.from("feedback").update({ user_id: null }).eq("user_id", uid);
    const del = await admin.auth.admin.deleteUser(uid);
    if (del.error) return json({ error: "delete failed" }, 500);
    return json({ deleted: true, appleRevoked: revoked });
  }

  return json({ error: "unknown action" }, 400);
});
