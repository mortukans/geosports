// notify-feedback — emails the owner about each new bug report or feature request.
// Called by a database trigger (pg_net) right after a feedback row is inserted:
//   POST { id }   header x-notify-secret: <NOTIFY_SECRET>
// Sends through Resend; screenshots are linked as signed URLs valid for 7 days.
import { createClient } from "jsr:@supabase/supabase-js@2";

const RESEND_KEY = Deno.env.get("RESEND_API_KEY")!;
const SECRET = Deno.env.get("NOTIFY_SECRET")!;
const TO = Deno.env.get("NOTIFY_EMAIL") ?? "mortukans@gmail.com";
const FROM = Deno.env.get("NOTIFY_FROM") ?? "GeoSports <onboarding@resend.dev>";

const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false },
});

const esc = (s: unknown) =>
  String(s ?? "").replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]!));

Deno.serve(async (req) => {
  if (req.headers.get("x-notify-secret") !== SECRET) return new Response("forbidden", { status: 403 });
  const { id } = await req.json();
  const { data: f, error } = await admin.from("feedback").select("*").eq("id", id).single();
  if (error || !f) return new Response("not found", { status: 404 });

  let account = "guest / deleted";
  if (f.user_id) {
    const { data: p } = await admin.from("profiles").select("username").eq("id", f.user_id).maybeSingle();
    const { data: u } = await admin.auth.admin.getUserById(f.user_id);
    account = [p?.username, u?.user?.email, u?.user?.is_anonymous ? "guest" : null].filter(Boolean).join(" · ") || f.user_id;
  }
  const links: string[] = [];
  for (const path of f.image_paths ?? []) {
    const { data } = await admin.storage.from("feedback").createSignedUrl(path, 7 * 24 * 3600);
    if (data?.signedUrl) links.push(data.signedUrl);
  }
  const kind = f.kind === "bug" ? "Bug report" : "Feature request";
  const subject = `GeoSports ${kind} ${f.ticket}${f.area ? " · " + f.area : ""}`;
  const rows: [string, unknown][] = [
    ["Ticket", f.ticket], ["Area", f.area], ["Screen", f.screen], ["Importance", f.importance],
    ["Sent via", f.via], ["Wants a reply", f.wants_reply ? "yes" : "no"], ["Account", account],
    ["App version", f.app_version], ["Device", f.device ? JSON.stringify(f.device) : null], ["Time", f.created_at],
  ];
  const html = `<h2 style="font-family:sans-serif">${esc(kind)}</h2>
<p style="font-family:sans-serif;font-size:15px;white-space:pre-wrap">${esc(f.body)}</p>
<table style="font-family:sans-serif;font-size:13px">${rows.filter(([, v]) => v != null && v !== "")
    .map(([k, v]) => `<tr><td style="color:#666;padding-right:12px">${esc(k)}</td><td>${esc(v)}</td></tr>`).join("")}</table>
${links.length ? `<p style="font-family:sans-serif">${links.map((l, i) => `<a href="${esc(l)}">Screenshot ${i + 1}</a>`).join(" · ")} (links valid 7 days)</p>` : ""}`;

  const r = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: { Authorization: `Bearer ${RESEND_KEY}`, "Content-Type": "application/json" },
    body: JSON.stringify({ from: FROM, to: [TO], subject, html }),
  });
  const out = await r.text();
  return new Response(out, { status: r.ok ? 200 : 502 });
});
