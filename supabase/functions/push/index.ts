// push: sends Arka's ringing notifications to the staff's phones through Firebase Cloud Messaging (Build 16,
// part G1; note 33). The database's job calls it each minute when something waits (pg_cron through pg_net)
// with the header x-arka-token, a token only the database and the job know; the function reads what is due
// (push_due), sends it with the Firebase service account (secret FIREBASE_SERVICE_ACCOUNT_JSON, never in the
// code), and tells the database what went and which phones are gone (push_done).
//
// Build 20 (piece G, live location): it also sends the wakes, a data push with nothing to see (kind live_wake, high
// priority) that starts an office phone's location service when Android stopped it: from the CEO's live map, at
// once, and for a phone quiet for 15 minutes.
//
// POST {"action": "send"} answers {"sent": n, "gone": n, "woken": n}; errors: not_configured, not_allowed,
// firebase_auth_failed.
//
// It is deployed with the gateway's token check off; the hook token is checked by the database.
import { createClient } from 'npm:@supabase/supabase-js@2';

function defaultKey(listName: string, legacyName: string): string {
  try {
    const list = JSON.parse(Deno.env.get(listName) ?? '{}') as Record<string, unknown>;
    if (typeof list.default === 'string' && list.default) return list.default;
  } catch {
    // not set on this project; use the legacy key
  }
  return Deno.env.get(legacyName) ?? '';
}

const SUPABASE_URL = (Deno.env.get('SUPABASE_URL') ?? '').replace(/\/+$/, '');
const SERVICE_KEY = defaultKey('SUPABASE_SECRET_KEYS', 'SUPABASE_SERVICE_ROLE_KEY');

type Due = { id: string; to_staff: string; kind: string; title: string; body: string; ref_table: string | null; ref_id: string | null; tokens: string[] };
type Wake = { id: string; staff_id: string; tokens: string[] };
type ServiceAccount = { client_email: string; private_key: string; project_id: string };

function reply(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });
}

function b64url(bytes: Uint8Array | string): string {
  const raw = typeof bytes === 'string' ? new TextEncoder().encode(bytes) : bytes;
  let s = '';
  for (const b of raw) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

// A Google access token for Firebase Cloud Messaging, from the service account (a signed JWT, RS256).
async function accessToken(sa: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const head = b64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claims = b64url(JSON.stringify({
    iss: sa.client_email,
    scope: 'https://www.googleapis.com/auth/firebase.messaging',
    aud: 'https://oauth2.googleapis.com/token',
    iat: now,
    exp: now + 3600,
  }));
  const pem = sa.private_key.replace(/-----[^-]+-----/g, '').replace(/\s+/g, '');
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey('pkcs8', der, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign']);
  const sig = new Uint8Array(await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(`${head}.${claims}`)));
  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion: `${head}.${claims}.${b64url(sig)}` }),
  });
  const data = (await res.json()) as { access_token?: string };
  if (!res.ok || !data.access_token) throw new Error('firebase_auth_failed');
  return data.access_token;
}

// Where a tap opens: the lead, or My Day.
function routeOf(d: Due): string {
  return d.ref_table === 'leads' && d.ref_id ? `/leads/${d.ref_id}` : '/my-day';
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method !== 'POST') return reply(405, { error: 'post_only' });
  if (!SUPABASE_URL || !SERVICE_KEY) return reply(500, { error: 'not_configured' });
  const admin = createClient(SUPABASE_URL, SERVICE_KEY, { auth: { persistSession: false, autoRefreshToken: false } });
  // Tell the database this function's address on every call, so its job knows where to call.
  await admin.rpc('push_hook', { p_url: `${SUPABASE_URL}/functions/v1/push` });

  const token = req.headers.get('x-arka-token') ?? '';
  const { data: due, error: dueError } = await admin.rpc('push_due', { p_token: token, p_limit: 100 });
  if (dueError) return reply(403, { error: 'not_allowed' });
  const items = ((due as { push?: Due[] })?.push ?? []) as Due[];
  const wakes = ((due as { wake?: Wake[] })?.wake ?? []) as Wake[];
  if (items.length === 0 && wakes.length === 0) return reply(200, { sent: 0, gone: 0, woken: 0 });

  let sa: ServiceAccount;
  try {
    sa = JSON.parse(Deno.env.get('FIREBASE_SERVICE_ACCOUNT_JSON') ?? '') as ServiceAccount;
    if (!sa.client_email || !sa.private_key || !sa.project_id) throw new Error('missing');
  } catch {
    return reply(500, { error: 'not_configured' });
  }
  let bearer: string;
  try {
    bearer = await accessToken(sa);
  } catch {
    return reply(502, { error: 'firebase_auth_failed' });
  }

  const sent: string[] = [];
  const gone: string[] = [];
  const woken: string[] = [];
  // One message to one phone; true when Firebase took it. A token Firebase no longer knows is gone.
  const send = async (t: string, message: Record<string, unknown>): Promise<boolean> => {
    const res = await fetch(`https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${bearer}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({ message: { token: t, ...message } }),
    });
    if (res.ok) return true;
    const text = await res.text();
    if ((res.status === 404 || /UNREGISTERED|INVALID_ARGUMENT.*token|registration-token-not-registered/i.test(text)) && !gone.includes(t)) gone.push(t);
    return false;
  };
  for (const d of items) {
    let any = false;
    for (const t of d.tokens) {
      const ok = await send(t, {
        notification: { title: d.title || 'Arka', body: d.kind === 'dial' ? 'Tap to call on this phone' : d.body },
        data: { kind: d.kind, route: routeOf(d), id: d.id, ...(d.kind === 'dial' ? { phone: d.body } : {}) },
        android: { priority: 'HIGH' },
      });
      any = any || ok;
    }
    if (any || d.tokens.length === 0) sent.push(d.id);
  }
  // the wakes: data only, so nothing shows on the phone; high priority, so a sleeping phone gets it now
  for (const w of wakes) {
    let any = false;
    for (const t of w.tokens) {
      const ok = await send(t, { data: { kind: 'live_wake', id: w.id }, android: { priority: 'HIGH', ttl: '120s' } });
      any = any || ok;
    }
    if (any || w.tokens.length === 0) woken.push(w.id);
  }
  await admin.rpc('push_done', { p_token: token, p_ids: sent, p_gone: gone, p_wakes: woken });
  return reply(200, { sent: sent.length, gone: gone.length, woken: woken.length });
});
